(import ./thicket :prefix "")
(import gp/tui)

# The symbiont's side: what a handle follows its view with.

(def- watch/lapse
  "Seconds a watch lives unawaited before the next watch takes it away."
  120)

(defn- watch/token []
  (string/join (map |(string/format "%02x" $) (os/cryptorand 8))))

(defn- ^watch/open
  "Subscribes a watch under `token` and lets watches long unawaited go."
  [view token chan topics]
  (make-update
    (fn [&]
      (def now (os/time))
      (def watches (or (view :handle/watches) (put view :handle/watches @{})))
      (eachp [t w] (table/clone (view :handle/watches))
        (when (< (w :seen) (- now watch/lapse))
          (eachp [_ chans] (get view :notify {})
            (while (def i (index-of (w :chan) chans)) (array/remove chans i)))
          (put watches t nil)))
      (each topic topics
        (update-in view [:notify topic] |(array/push (or $ @[]) chan)))
      (put (view :handle/watches) token
           @{:chan chan :topics topics :seen now}))
    "open handle watch"))

(defn- ^watch/close
  "Unsubscribes the watch under `token`."
  [view token]
  (make-update
    (fn [&]
      (when-let [w (get-in view [:handle/watches token])]
        (eachp [_ chans] (get view :notify {})
          (while (def i (index-of (w :chan) chans)) (array/remove chans i)))
        (put (view :handle/watches) token nil)))
    "close handle watch"))

(def membrane/funcs
  ```
  Membrane RPC functions by which a handle follows the view of the
  symbiont it reaches, for the symbiont to merge into its own.

  A watch is a subscription kept between calls, so nothing sent between
  one await and the next is lost: `:handle/watch` opens one on topics and
  names it, `:handle/await` waits on it at most the seconds given and
  returns the topics sent meanwhile (empty when none, `:stand-down` when
  the symbiont is leaving), `:handle/view` gives the values of keys of
  the view, and `:handle/unwatch` closes a watch. One unawaited for two
  minutes is closed by the next watch opened.
  ```
  @{:handle/watch
    (fn [_ topics]
      (def topics [;topics stage/stand-down])
      (def token (watch/token))
      (produce/applied [(^watch/open (dyn :view) token
                                     (ev/chan (inc (length topics))) topics)])
      token)
    :handle/await
    (fn [_ token secs]
      (def w (get-in (dyn :view) [:handle/watches token]))
      (assert w "unknown watch")
      (put w :seen (os/time))
      (def [ok taken]
        (protect (ev/with-deadline (min secs 60)
                   (notify/take (w :chan) (w :topics)))))
      (put w :seen (os/time))
      (cond
        (not ok) @[]
        (or (nil? taken) (= [stage/stand-down] taken)) :stand-down
        taken))
    :handle/view
    (fn [_ ks]
      (def view (dyn :view))
      (tabseq [k :in ks] k (get view k)))
    :handle/unwatch
    (fn [_ token]
      (produce/applied [(^watch/close (dyn :view) token)])
      :ok)})

# The handle's side.

(def- await/secs "Seconds one await waits on the symbiont." 25)

(defn connect
  ```
  Opens an RPC client to the symbiont the handle `config` reaches. A
  `timeout` other than the client's own lets a call wait that long.
  ```
  [config &opt timeout]
  (def client (rpc/client ;(server/host-port (config :rpc))
                          (config :name) (config :psk)))
  (if timeout (put client :timeout timeout))
  client)

(defn once
  ```
  Calls the method `cmd` names on the symbiont the handle `config`
  reaches, with `args`, and prints what it answers.
  ```
  [config &opt cmd & args]
  (unless cmd
    (eprint "usage: " (config :name) " method [args...]")
    (os/exit 2))
  (def client (connect config))
  (defer (:close client)
    (pp (apply (keyword cmd) client args))))

(defn- choices
  ```
  The choices the cloud of the explanation offers, when it explains the
  line as it stands.
  ```
  [state]
  (def said (state :explanation))
  (def offered (and (dictionary? said) (said :choices)))
  (if (and (present? offered)
           (= (state :explained) (tui/editor/text (state :editor))))
    offered))

(defn- spans
  ```
  Where each choice of the cloud is drawn, for a click to find it: the
  explanation's lines start at the screen row `top`, each indented by
  two. Each span is `{:row :from :to :choice}`, from zero, `:to` past
  its last column.
  ```
  [state top]
  (seq [[i {:at [r c]}] :pairs (or (choices state) [])
        :let [line (get-in state [:explanation :lines r])]
        :when (and (indexed? line) (< c (length line)))
        :let [from (+ 2 (sum (map tui/line-width (slice line 0 c))))]]
    {:row (+ top r) :from from :to (+ from (tui/line-width (line c)))
     :choice i}))

(def- aside/room
  "Columns the console keeps at the least before an aside is drawn beside it."
  44)

(defn aside/width
  ```
  The columns of `cols` the console keeps when the lines `aside` are
  drawn beside it, or nil when they leave it too few. The aside takes
  its widest line and a margin, the rule between them two more.
  ```
  [aside cols]
  (when (present? aside)
    (def left (- cols (max ;(map tui/line-width aside)) 4))
    (if (>= left aside/room) left)))

(defn- render [state]
  (def {:term term :app app :view view :editor ed} state)
  (def [rows all] (tui/size))
  (def aside (if-let [f (app :aside)] (f view)))
  (def left (aside/width aside all))
  (def cols (or left all))
  (put state :left cols)
  (def [live cursor] (tui/editor/render ed cols))
  (def blocks ((get app :render (fn [&] [])) view cols))
  (each b blocks
    (if (table? b) (put b :scroll (state :scroll))))
  (defn indented [line style]
    (cond
      (nil? line) ""
      (bytes? line) ["  " (tui/styled style line)]
      ["  " ;(if (indexed? line) line [line])]))
  (defn picked [piece]
    (tui/styled [:reverse :yellow :bold] (if (dictionary? piece) (piece :text) piece)))
  (defn lines-of [said style]
    (if (and (dictionary? said) (said :lines))
      (let [[r c] (if-let [i (state :choice)] (get-in said [:choices i :at]) [])]
        (seq [[i line] :pairs (said :lines)]
          (indented (if (= i r) (put (array ;line) c (picked (line c))) line)
                    style)))
      [(indented said style)]))
  (def laid
    (tui/stack
      rows
      live
      [;(lines-of (state :explanation) :dim)
       (if (state :online)
         (indented (state :message) :cyan)
         (indented (string "offline" (if-let [f (state :failure)] (string ": " f) ""))
                   :red))]
      (tui/rule cols)
      ;blocks))
  (put state :scroll (laid :scroll))
  # Where things are drawn, for a click to tell what it fell on.
  (put state :spans (spans state (length live)))
  (put state :flex [(laid :top) (laid :height)])
  (tui/present term
               (if left
                 (tui/beside (laid :lines) (slice aside 0 (min rows (length aside))) left)
                 (laid :lines))
               (if (state :input?) cursor)))

(def- Render (make-effect (fn [_ state _] (render state)) "handle render"))

(defn- drawn
  "The event of `update` named `name`, the screen drawn again after it."
  [update name]
  (make-event {:update update :effect (fn [_ state _] (render state))} name))

(defn- ^status [online &opt failure]
  (drawn
    (fn [_ state]
      (put state :online online)
      (put state :failure failure))
    "handle status"))

(defn- commands
  "The client commands go over, opened again when its line broke."
  [state]
  (def client (state :commands))
  (if (and client (client :stream))
    client
    ((put state :commands (connect (state :config))) :commands)))

(def- explain/quiet
  "Seconds typing stands still before the explanation is asked for."
  0.1)

(defn- ^explain
  ```
  Asks the app what the live line would do, once typing has stood still
  a moment, as the web console asks. An answer overtaken by later typing
  is let go.
  ```
  []
  (var n nil)
  (make-event
    {:update (fn [_ state]
               (set n (inc (get state :explain/n 0)))
               (put state :explain/n n))
     :watch
     (fn [_ state _]
       (when-let [explain (and (state :online) (get-in state [:app :explain]))]
         (producer
           (ev/sleep explain/quiet)
           (when (= n (state :explain/n))
             (def text (tui/editor/text (state :editor)))
             (def line
               (try (explain (commands state) (state :view) text)
                 ([err] (put state :commands nil) (tui/styled :red (string err)))))
             (if (= n (state :explain/n))
               (produce (drawn (fn [_ state]
                                 (put state :explanation line)
                                 (put state :explained text)
                                 (put state :choice nil))
                               "handle explanation")))))))}
    "handle explain"))

(defn- ^view [values]
  (make-event
    {:update (fn [_ state] (merge-into (state :view) values))
     # What the line would do depends on the view as well as on the line.
     :watch [(^explain)]
     :effect (fn [_ state _] (render state))}
    "handle view"))

(defn- ^message [message]
  (drawn
    (fn [_ state] (put state :message message))
    "handle message"))

(defn- follow
  ```
  A Producer that keeps the view of `state` as the symbiont has it: it
  fetches the view whenever the topics it watches are sent, and when the
  line breaks, or the symbiont cannot be reached at all, says so and
  tries again.
  ```
  [state]
  (def {:config config :app app} state)
  (def topics (get app :topics []))
  (def ks (get app :keys topics))
  (producer
    (forever
      (var client nil)
      (try
        (do
          # A symbiont out of reach fails the connect itself, and that is
          # one more broken line, not the end of the session.
          (set client (connect config (+ await/secs 10)))
          (def token (:handle/watch client topics))
          (produce (^status true) (^view (:handle/view client ks)))
          (forever
            (def taken (:handle/await client token await/secs))
            (cond
              (= :stand-down taken) (error "the symbiont stood down")
              (present? taken) (produce (^view (:handle/view client ks))))))
        ([err] (produce (^status false (string err)))))
      (if client (protect (:close client)))
      (ev/sleep 2))))

(def- message/beat
  "Seconds each line of a message shows before the next one."
  1)

(defn- ^submit
  ```
  Submits `text` and shows the message it answers with. The lines of a
  message of more lines show one after another, the last one staying; a
  later message cuts them short.
  ```
  [text advance]
  (make-watch
    (fn [_ state _]
      (def {:app app :view view} state)
      (producer
        (def n (inc (get state :message/n 0)))
        (put state :message/n n)
        (def message
          (try ((app :submit) (commands state) view text advance)
            ([err] (put state :commands nil) (string "Error: " err))))
        (def said
          (cond
            (not (and (dictionary? message) (message :lines))) [message]
            (empty? (message :lines)) [nil]
            (message :lines)))
        (eachp [i line] said
          (if (pos? i) (ev/sleep message/beat))
          (if (= n (state :message/n)) (produce (^message line))))))
    "handle submit"))

(defn- quit [state]
  ((state :leave) (state :term) 0))

(defn- idle?
  ```
  Whether the session has stood the app's `:idle` seconds without a key
  from the terminal by the clock reading `now`; never when it says none.
  ```
  [state now]
  (when-let [secs (get-in state [:app :idle])]
    (>= (- now (state :touched)) secs)))

(def- Tick
  (make-event
    {:update (fn [_ state] (if (idle? state (os/clock :monotonic)) (quit state)))
     :effect (fn [_ state _] (render state))}
    "handle tick"))

(def- editor/opts
  ```
  The live line: Ctrl+Enter submits it, Enter or Alt+Enter breaks it. The
  handle submits it on Enter when the app says so, see `enter-submits?`.
  ```
  {:prompt "> " :submit [:ctrl-enter] :newline [:enter :alt-enter]})

(defn- leave-line
  "Leaves the line, done or cancelled, for the dashboard to have the keys."
  [state]
  (put state :input? false)
  (put state :quick nil))

(defn- asked
  "The app's table `k` as it stands, asked of it when it is a function."
  [state k]
  (def t (get-in state [:app k]))
  (if (function? t) (t) t))

(defn- quick-line
  "The line the quick key `text` begins, by the app's `:quick` as it stands."
  [state text]
  (get (asked state :quick) text))

(defn- enter-submits?
  ```
  Whether Enter submits the line `text`, by the app's `:submits?`, asked
  with the quick key that began the line; Enter submits every line of an
  app that says nothing.
  ```
  [state text]
  ((get-in state [:app :submits?] (fn [&] true)) text (state :quick)))

(def- hold/secs
  "Seconds a quick key of the app's `:hold` is held before its line is submitted."
  0.75)

(def- hold/repeat
  ```
  Seconds at most between one repeat of a held key and the next. The
  terminal says nothing of a key let go, so a key is held while its
  repeats keep coming.
  ```
  0.25)

(defn- ^key [k]
  (def key (k :key))
  (var submitted nil)
  (var changed false)
  (make-event
    {:update
     (fn [_ state]
       (def [rows cols] (tui/size))
       (def page (max 1 (- rows 10)))
       (def ed (state :editor))
       (def choice (state :choice))
       (def now (os/clock :monotonic))
       (def hold (state :hold))
       (def again (and hold (= key :char) (= (k :text) (hold :text))))
       (def repeating (and again (< (- now (hold :last)) hold/repeat)))
       (unless again (put state :hold nil))
       # A window resized by the window manager is no one at the keys.
       (unless (= key :resize) (put state :touched now))
       (cond
         (= key :ctrl-c) (quit state)
         # The repeats of a key held past its submit are let go.
         (and repeating (hold :fired)) (put hold :last now)
         (and again (not (hold :fired)) (state :input?)
              (= (hold :line) (tui/editor/text ed)))
         # A held quick key is not typed again, and held long enough it
         # submits its line, as Enter does.
         (do
           (put hold :last now)
           (when (and repeating (>= (- now (hold :since)) hold/secs))
             (put hold :fired true)
             (set submitted [(tui/editor/text ed) false])
             (tui/editor/submit ed)
             (leave-line state)))
         (= key :wheel) (update state :scroll + (* 3 (k :dy)))
         (= key :mouse)
         # A left click on a button of the cloud takes it into the line,
         # and one on a line of the scrolled block submits what the app's
         # `:click` makes of it.
         (when (and (k :press) (= 0 (k :button)))
           (def [r c] [(dec (k :row)) (dec (k :col))])
           (def [top height] (get state :flex [0 0]))
           (if-let [span (find |(and (= r ($ :row)) (<= ($ :from) c) (< c ($ :to)))
                               (get state :spans []))]
             (do
               (tui/editor/set ed (get-in state [:explanation :choices (span :choice) :text]))
               (put state :choice nil)
               (put state :input? true)
               (set changed true))
             (when-let [click (get-in state [:app :click])
                        _ (and (<= top r) (< r (+ top height))
                               (< c (get state :left (inc c))))
                        line (click (state :view) (+ (- r top) (get state :scroll 0)))]
               (set submitted [line false]))))
         (and (state :input?) (= key :tab))
         # Tab takes the focus from the line to the cloud, its first
         # button, and on to the next one; Shift+Tab gives it back to the
         # line. The line is left as it is.
         (if (k :shift)
           (put state :choice nil)
           (when-let [offered (choices state)]
             (put state :choice (if choice (% (inc choice) (length offered)) 0))))
         (and choice (or (= key :enter) (= " " (k :text))))
         # Space or Enter takes the picked one into the line, as a click.
         (do
           (tui/editor/set ed (get-in state [:explanation :choices choice :text]))
           (put state :choice nil)
           (set changed true))
         (and choice (= key :esc)) (put state :choice nil)
         (state :input?)
         (do
           (put state :choice nil)
           (cond
             # Esc cancels the line, and the dashboard has the keys again.
             (= key :esc)
             (do (tui/editor/set ed "")
               (leave-line state)
               (set changed true))
             (case (if (and (= key :enter) (enter-submits? state (tui/editor/text ed)))
                     :submit
                     (tui/editor/key ed k (get state :left cols)))
               # A line that says anything is submitted, and the
               # dashboard has the keys again.
               :submit (when (present? (string/trim (tui/editor/text ed)))
                         (set submitted [(tui/editor/text ed) (truthy? (k :shift))])
                         (tui/editor/submit ed)
                         (leave-line state))
               :changed (set changed true))))
         (and (= key :char) (quick-line state (k :text)))
         # A quick key begins its line, which keeps the key for
         # `:submits?`. One of `:hold` is followed, to be held.
         (do
           (def line (quick-line state (k :text)))
           (tui/editor/set ed line)
           (put state :hold (if (get (asked state :hold) (k :text))
                              @{:text (k :text) :line line :since now :last now}))
           (put state :input? true)
           (put state :quick (k :text))
           (set changed true))
         (case [key (k :text)]
           [:char "q"] (quit state)
           [:char "i"] (put state :input? true)
           [:char "j"] (update state :scroll inc)
           [:char "k"] (update state :scroll dec)
           [:down nil] (update state :scroll inc)
           [:up nil] (update state :scroll dec)
           [:pgdn nil] (update state :scroll + page)
           [:pgup nil] (update state :scroll - page)
           [:home nil] (put state :scroll 0))))
     :watch (fn [&]
              (cond
                submitted [(^submit ;submitted) (^explain)]
                changed (^explain)))
     :effect (fn [_ state _] (render state))}
    "handle key"))

(defn session
  ```
  Runs the handle `config` as a live session in the terminal: the live
  line on top, what Ctrl+Enter would do under it, then what `app` draws
  of the symbiont's view, followed as it changes.

  `app` is a table of:
  * `:topics` -- the view topics to follow, `:keys` -- the view keys to
    fetch, the topics by default,
  * `:render` -- `(fn [view cols])` returning the blocks under the live
    line, as `tui/stack` takes them; a table among them scrolls,
  * `:explain` -- `(fn [client view text])` returning what submitting
    `text` would do, asked once typing stands still a moment,
  * `:submit` -- `(fn [client view text advance])` doing it over
    `client` and returning the message to show; `advance` when Shift was
    held. A message of more lines, `{:lines lines}`, shows them one after
    another, a second each,
  * `:quick` -- a table from a key's text to the line it begins outside
    the line, ahead of the handle's own keys: with `{"b" "/b"}`, `b3`
    and Enter submit `/b3`. A function `(fn [])` returning the table is
    asked at every key, for quick keys that change with what the app is
    doing,
  * `:hold` -- a table whose keys are quick keys that submit their line
    when held, or a function returning it, asked as `:quick` is,
  * `:submits?` -- `(fn [text quick])` telling whether Enter submits the
    line `text` or breaks it, asked at every Enter in the line; `quick`
    is the text of the quick key that began the line, or nil. Enter
    submits every line by default,
  * `:click` -- `(fn [view i])` returning the line a left click on the
    line `i` of the scrolled block submits, or nil when it does nothing,
  * `:mouse` -- false to leave the mouse to the terminal, to select
    with: nothing is clicked then, and the wheel is the terminal's,
  * `:input?` -- false to begin out of the line, the dashboard having
    the keys; the session begins in the line by default,
  * `:aside` -- `(fn [view])` returning lines to draw beside everything
    else, top to bottom, when the terminal is wide enough for both; the
    rest is then drawn in the columns left of them. Nothing of it is
    clicked or scrolled,
  * `:idle` -- the seconds without a key from the terminal after which
    the session leaves, as q leaves it, even with text in the line. A
    resize is not a key here, nor is anything from the symbiont. A
    session never leaves for this by default.

  What `:explain` and `:submit` return is a line: a string, or pieces as
  gp/tui draws them. `:explain` can give more lines as `{:lines lines}`,
  and with them `:choices`, each `{:text text :at [row col]}`: the line
  `text` that the piece `col` of the line `row` leaves, as a button of
  the cloud does.

  Ctrl+Enter submits the line, unless it is blank, and leaves it; Enter
  does so when `:submits?` says it does, and breaks the line otherwise;
  Alt+Enter breaks it. Esc cancels the line: it is emptied and left.
  Tab takes the focus to the choices, the first of them, and Tab again
  to the next; Space or Enter takes the picked one into the line, and
  Shift+Tab or Esc give the focus back to the line. Out of the line, `i`
  comes back to it, j/k, arrows, PgUp/PgDn and the wheel scroll, q
  quits; Ctrl+C quits anywhere. A key of `:quick` begins its line
  there, with what it begins already typed; one of `:hold` held for
  `hold/secs` submits it. A left click on a button of the cloud takes it
  into the line, as Tab and Enter do, and one on a line of the scrolled
  block submits what `:click` makes of it.
  ```
  [config app]
  # What is said on stderr while the alternate screen is up would leave
  # with it, so it is kept and said once the terminal is given back.
  (def said @"")
  (def stderr* stderr)
  (defn leave [term code]
    (tui/close term)
    (file/write stderr* said)
    (file/flush stderr*)
    (os/exit code))
  (with-dyns [:err said]
    (def term (tui/open {:mouse (get app :mouse true)}))
    (def state @{:config config :app app :term term :leave leave
                 :view @{} :online false :message nil
                 :editor (tui/make-editor editor/opts)
                 :input? (get app :input? true) :scroll 0
                 :touched (os/clock :monotonic)})
    (defn on-error [_ err]
      (match err
        [kind event fiber]
        (do (eprintf "%s failed for %s with error: %s" kind
                     (get event :name) (fiber/last-value fiber))
          (debug/stacktrace fiber))
        (eprint err))
      (leave term 1))
    (def [ok res]
      (protect
        (-> (make-manager state on-error)
            (:transact Render
                       (make-watch (fn [&] (tui/key-producer term ^key)))
                       (make-watch (fn [&] (tui/ticker 1 (fn [] Tick))))
                       (make-watch (fn [&] (follow state))))
            :await)))
    # Every producer of the session lives for ever, so one that returns
    # at all is a failure, said or not.
    (eprint "The session ended: " (if ok "its producers finished" res))
    (leave term 1)))

(defn run
  ```
  Runs the handle `config` with `app`, see `session`: with `args` once,
  by `:once` of `app` (`once` by default), and with none in a terminal as
  a live session.
  ```
  [config app args]
  (if (or (present? args) (not (tui/terminal?)) (nil? (app :submit)))
    (apply (get app :once once) config args)
    (session config app)))

(defmacro main
  "Defines a handle executable entry point around `run`."
  [config app]
  ~(defn main
     "Main entry into a handle executable."
     [_ & args]
     (,run ,config ,app args)
     (,os/exit 0)))
