(use spork/test)
(import ../twm/thicket :prefix "")
(import ../twm/demiurge :prefix "")
(import ../twm/navigation :prefix "")
(import spork/path)
(import gp/net/rpc)

# A subthicket is a thicket's Demiurge supervised by another Demiurge. What
# matters is not what any one event does but what real processes do to one
# another -- which of them is raised where, who stops whom, and what is left
# running when one of them dies -- so these raise a real parent, a real
# child thicket and a real peer of the child, and look at them from outside.

(def root (path/abspath "test/_subthicket"))
(def twm-source (path/abspath "twm"))
(def psk/parent "parent-psk-parent-psk-parent-psk")
(def psk/child "child-psk-child-psk-child-psk-ch")
(def base (+ 21000 (* 10 (math/floor (* 300 (math/random))))))
(def psk/top "top-psk-top-psk-top-psk-top-psk-")
(def ports {:parent (+ base 1) :child (+ base 2) :sleeper (+ base 3)
            :door (+ base 4) :top (+ base 5) :middle-door (+ base 6)
            :operators (+ base 7) :elsewhere (+ base 8)})
(defn at [k] (string "localhost:" (ports k)))

(defn rm-tree
  ```
  Removes `p` and all it holds. Windows refuses to delete a file for a
  moment after the process that held it has gone, so a refusal is tried
  again for a few seconds before it counts.
  ```
  [p]
  (when (os/stat p)
    (if (= :directory (os/stat p :mode))
      (do (each f (os/dir p) (rm-tree (path/join p f))) (os/rmdir p))
      (do
        (var tries 0)
        (while (not (first (protect (os/rm p))))
          (when (> (++ tries) 50) (os/rm p))
          (ev/sleep 0.1))))))

(defn import-line
  "An import of the twm module `module` from a file in `dir`."
  [dir module]
  (def rel (path/relpath dir (path/join twm-source module)))
  (string "(import " (string/replace-all "\\" "/" rel) " :prefix \"\")"))

(defn demiurge-script
  "A thicket's Demiurge, reading its whole configuration from CONF."
  [dir]
  (string
    (import-line dir "thicket") "\n"
    (import-line dir "navigation") "\n"
    (import-line dir "demiurge") "\n"
    (import-line dir "schema") "\n"
    "(def config (load-config))\n"
    "(spit \"pid\" (string (os/getpid)))\n"
    "(def initial-state\n"
    "  ((=<> (=>symbiont/initial-state :demiurge)\n"
    "        (>update :rpc (update-rpc rpc-funcs))\n"
    "        (>put :config config)\n"
    "        (>put :nav/symbiont =>symbiont/initial-state)) config))\n"
    "(demiurge/main initial-state [HeartCheck PrepareView RPC Ready])\n"))

(defn sleeper-script
  "A peer that does nothing but answer its mycelium."
  [dir]
  (string
    (import-line dir "thicket") "\n"
    (import-line dir "symbiont") "\n"
    "(def config (merge @{} (parse (slurp (os/getenv \"CONF\")))))\n"
    "(spit \"sleeper.pid\" (string (os/getpid)))\n"
    "(put config :rpc ((update-rpc @{}) (config :rpc)))\n"
    # Sandboxed by its own setup, as a peer granted only some :caps is:
    # what watches its supervisor must already be in place by then.
    "(def Sandbox (make-effect (fn [&] (sandbox :env :fs :threads :subprocess)) \"sandbox\"))\n"
    "(main config (^rpc/start AetherReady) Sandbox)\n"))

(def child-dir (path/join root "child"))
(def parent-dir (path/join root "parent"))

(def child-config
  {:name "child"
   :deploy {:host "localhost" :build-path child-dir
            :release-path (path/join child-dir "_release")
            :data-path (path/join child-dir "data")}
   :runtime {:debug false :log true}
   :mycelium {:psk psk/child
              :nodes {:demiurge {:rpc (at :child) :peers [:sleeper]}
                      :sleeper {:rpc (at :sleeper) :peers []}}}
   :membrane {:nodes {:demiurge {:rpc (at :child)}}}
   :symbionts {:demiurge {:entry "demiurge.janet" :builder false
                          :autostart [:sleeper] :builds [:sleeper]}
               :sleeper {:entry "sleeper.janet"}}})

(def parent-config
  {:name "parent"
   :deploy {:host "localhost" :build-path parent-dir
            :release-path (path/join parent-dir "_release")
            :data-path (path/join parent-dir "data")}
   :runtime {:debug false :log true}
   :mycelium {:psk psk/parent
              :nodes {:demiurge {:rpc (at :parent) :peers [:child]}
                      :child {:rpc (at :door)}}}
   :membrane {:nodes {:demiurge {:rpc (at :parent)}}}
   :symbionts {:demiurge {:entry "demiurge.janet" :builder false
                          :autostart [:child] :builds [:child]}
               :child {:entry "demiurge.janet" :shutdown 30
                       :subthicket {:build-path child-dir :run-peers true
                                    :log (path/join child-dir "data" "demiurge.log")}}}})

(defn lay-out []
  (rm-tree root)
  (each d [root child-dir parent-dir (path/join child-dir "data") (path/join parent-dir "data")]
    (os/mkdir d))
  (spit (path/join child-dir "demiurge.janet") (demiurge-script child-dir))
  (spit (path/join child-dir "sleeper.janet") (sleeper-script child-dir))
  (spit (path/join child-dir "conf.jdn") (string/format "%j" child-config))
  (spit (path/join parent-dir "demiurge.janet") (demiurge-script parent-dir))
  (spit (path/join parent-dir "conf.jdn") (string/format "%j" parent-config)))

(defn up?
  "Whether something accepts connections at `port`."
  [port]
  (def [ok conn] (protect (net/connect "localhost" port)))
  (when (and ok conn) (:close conn) true))

(defn eventually
  "Whether `f` holds within `seconds`, asked every tenth of a second."
  [f &opt seconds]
  (default seconds 20)
  # Measured on the clock: on Windows a refused localhost connection alone
  # takes seconds, so counting the sleeps would wait many times as long.
  (def deadline (+ (os/clock) seconds))
  (var held (truthy? (f)))
  (while (and (not held) (< (os/clock) deadline))
    (ev/sleep 0.1) (set held (truthy? (f))))
  held)

(defn call
  "Calls `method` at `port` with `psk`, or returns the failure."
  [port psk method & args]
  (def [ok answer]
    (protect
      (def c (rpc/client "localhost" (string port) "test" psk))
      (defer (:close c) (ev/with-deadline 5 (method c ;args)))))
  (if ok answer [:failed answer]))

(def logs
  "What each Demiurge raised by the test wrote to stderr, by its directory."
  @{})

(defn spawn-demiurge
  "Raises the Demiurge in `dir` the way a boot script or an operator would."
  [dir &opt env]
  (def environment (merge (os/environ)
                          {"CONF" (path/join dir "conf.jdn") :in :pipe :err :pipe}
                          (or env {})))
  (def janet (dyn *executable* "janet"))
  # Janet's :cd is not built for musl, as for the Demiurge itself.
  (def proc
    (if (= :windows (os/which))
      (os/spawn [janet "demiurge.janet"] :pe (put environment :cd dir))
      (os/spawn ["/bin/sh" "-c" `cd "$1" && shift && exec "$@"` "sh" dir janet "demiurge.janet"]
                :pe environment)))
  # Read into memory rather than into a file: Windows keeps a file handed
  # to a child open in this process, and the next suite could not remove it.
  (def log @"")
  (put logs dir log)
  (ev/spawn (while (:read (proc :err) 4096 log)))
  proc)

(defn pid-of [file] (when (os/stat file) (scan-number (string/trim (slurp file)))))

(defn kill [pid]
  (if (= :windows (os/which))
    (os/execute ["taskkill" "/F" "/PID" (string pid)] :p)
    (os/execute ["kill" "-9" (string pid)] :p)))

(defn all-down? []
  (not (some up? [(ports :parent) (ports :child) (ports :sleeper) (ports :door)])))

(defn alive?
  ```
  Whether the process `pid` still runs. Closed ports are not enough: a
  process can close every server it had and go on running, holding its
  store and its locks.
  ```
  [pid]
  (if (= :windows (os/which))
    (let [p (os/spawn ["tasklist" "/FI" (string "PID eq " pid) "/NH"] :p {:out :pipe})
          out (:read (p :out) :all)]
      (os/proc-wait p)
      (truthy? (string/find (string " " pid " ") (string out))))
    (zero? (os/execute ["sh" "-c" (string "kill -0 " pid " 2>/dev/null")] :p))))

(def quick
  ```
  Seconds a graceful departure of the whole herd may take. Shorter than the
  child's :shutdown, so a child the parent had to kill fails the test.
  ```
  20)

(defn herd
  "The pids of the running child and of its peer."
  []
  [(pid-of (path/join child-dir "pid")) (pid-of (path/join child-dir "sleeper.pid"))])

(defn gone?
  "Whether none of `pids` runs any more."
  [pids]
  (not (some alive? pids)))

(defn parent-log [] (string (get logs parent-dir "")))

(defn raise-herd
  "Raises the parent, asks it to run its peers, and waits for the child's peer."
  []
  (def parent (spawn-demiurge parent-dir))
  (assert (eventually |(up? (ports :parent))) "the parent rises")
  (call (ports :parent) psk/parent :run-peers)
  (assert (eventually |(up? (ports :door))) "the parent raises the child, which opens its parent's door")
  (assert (eventually |(up? (ports :sleeper)))
          "and the child, asked by the parent through that door, raises its own peer")
  parent)

(start-suite :scanner)
# A subthicket's stdout carries its Aether among whatever its builds write.
(let [[r w] (os/pipe)
      skipped @[]
      frame (aether/frame (marshal @{:op :ready}))
      scan (aether/scanner r |(array/push skipped $))]
  (:write w (string "generating executable c source build/x.c from x.janet...\n"
                    (string/slice frame 0 9)))
  (:write w (string (string/slice frame 9) "found native jhydro\nAETH02garbage"))
  (:write w frame)
  (:close w)
  (assert (deep= @{:op :ready} (scan)) "a frame is found among build output, even split across writes")
  (assert (deep= @{:op :ready} (scan)) "and a false start of a frame is stepped over")
  (assert (pos? (sum skipped)) "and what was stepped over is counted")
  (assert-error "the end of the stream is the end of the Aether" (scan)))
(end-suite)

(start-suite :policy)
(let [state @{:config parent-config :stop-timeout nil}]
  (assert (peer/subthicket state :child) "a subthicket is recognised by its :subthicket")
  (assert (nil? (peer/subthicket state :demiurge)))
  (assert (= 30 (peer/budget state :child)) "its own :shutdown is its budget")
  (assert (= 120 (peer/boot-window state :child)) "it is given longer to rise")
  (assert (not (peer/heartbeat? state :child)) "and missed heartbeats do not restart it")
  (assert (peer/heartbeat? @{:config child-config} :sleeper) "while they still restart an ordinary peer")
  (assert (= peer/patience (peer/budget @{:config child-config} :sleeper)))
  (assert (not= (subthicket/psk psk/parent :child) (subthicket/psk psk/parent :sibling))
          "every subthicket speaks with a key of its own"))
(end-suite)

(start-suite :standalone)
# Without a parent a thicket is exactly what it was: no door, no watching
# of a stdin that tells nothing, and alone on its data.
(lay-out)
(let [child (spawn-demiurge child-dir)]
  (:close (child :in))
  (assert (eventually |(up? (ports :child))) "a thicket rises by itself")
  (ev/sleep 1)
  (assert (up? (ports :child)) "and a stdin closed under it does not end it")
  (assert (not (up? (ports :door))) "and it opens no parent's door")
  (def second (spawn-demiurge child-dir))
  (assert (= 3 (os/proc-wait second)) "a second Demiurge for the same thicket refuses to serve")
  (assert (up? (ports :child)) "and leaves the first serving")
  (call (ports :child) psk/child :stop)
  (assert (= 0 (os/proc-wait child)) "and it stops as it always has"))
(end-suite)

(start-suite :nested)
(lay-out)
(def parent (raise-herd))
(def door-psk (subthicket/psk psk/parent :child))
(let [relation (parse (slurp (path/join parent-dir "data" "subthickets" "child.jdn")))]
  (assert (= (at :door) (relation :rpc)) "the child is told its parent's door")
  (assert (not= psk/parent (relation :psk)) "with its own key, not the parent's"))
(assert (match (call (ports :parent) psk/parent :state) [:running _ peers] (index-of :child peers))
        "the parent holds the child as a running peer")
(assert (match (call (ports :child) psk/child :state) [:bootstrapped] true [:running _ _] true)
        "the child keeps its own door for its own operators, with its own key")
(assert (= :pong (call (ports :door) door-psk :ping)) "the parent's door answers the parent's key for the child")
(assert (match (call (ports :door) (subthicket/psk psk/parent :sibling) :ping) [:failed _] true)
        "and refuses a sibling's")
(assert (match (call (ports :door) psk/child :ping) [:failed _] true)
        "and the child's own key")
(assert (string/find "Starting" (slurp (path/join child-dir "data" "demiurge.log")))
        "the child writes its log to its own file, not to its parent's Aether")
(def pids (herd))
(call (ports :parent) psk/parent :stop)
(assert (eventually |(gone? pids) quick)
        "stopping the parent ends the child, and the child its peer -- the processes, not only their doors")
(assert (= 0 (os/proc-wait parent)) "and the parent exits cleanly")
(assert (all-down?))
(assert (not (string/find "did not exit" (parent-log)))
        "nobody had to be killed on the way")
(assert (string/find "child generation 1 exited: 0" (parent-log))
        "the child left by itself")
(end-suite)

(start-suite :parent-killed)
(lay-out)
(def parent (raise-herd))
(def pids (herd))
(kill (pid-of (path/join parent-dir "pid")))
(os/proc-wait parent)
(assert (eventually |(gone? pids) quick)
        "when the parent is killed, the child leaves, and takes its own peer with it")
(assert (all-down?))
(end-suite)

(start-suite :child-killed)
(lay-out)
(def parent (raise-herd))
(def [first-child first-sleeper] (herd))
(kill first-child)
(assert (eventually |(not (alive? first-sleeper)) quick)
        "a killed child's peer notices and leaves instead of staying behind")
(assert (eventually |(and (up? (ports :door)) (not= first-child (pid-of (path/join child-dir "pid")))) 60)
        "and the parent raises a new child in its place")
(assert (eventually |(and (up? (ports :sleeper)) (not= first-sleeper (get (herd) 1))) quick)
        "which it asks to run its peers again, so the thicket comes back whole")
(def second-herd (herd))
(call (ports :parent) psk/parent :stop)
(assert (eventually |(gone? second-herd) quick) "and stops it as gracefully as the first")
(os/proc-wait parent)
(assert (not (string/find "did not exit" (parent-log))) "without killing it")
(end-suite)

(unless (= :windows (os/which))
  (start-suite :sigterm)
  (lay-out)
  (def parent (raise-herd))
  (def pids (herd))
  (os/proc-kill parent false :term)
  (assert (eventually |(gone? pids) quick) "SIGTERM stops the whole herd gracefully")
  (assert (= 0 (os/proc-wait parent)) "and the parent exits as asked, not killed")
  (assert (not (string/find "did not exit" (parent-log))) "with nobody killed on the way")
  (end-suite)

  # A child busy for longer than a ping's patience -- frozen here, compiling
  # in a release on the box -- has its parent's ping cut by the deadline,
  # and the cut takes the parent's only line to it along.
  (defn sigstop [pid] (os/execute ["kill" "-STOP" (string pid)] :p))
  (defn sigcont [pid] (os/execute ["kill" "-CONT" (string pid)] :p))

  (start-suite :line-lost)
  (lay-out)
  (def parent (raise-herd))
  (def pids (herd))
  (sigstop (first pids))
  (ev/sleep 6)
  (sigcont (first pids))
  (ev/sleep 3)
  (call (ports :parent) psk/parent :stop)
  (assert (eventually |(gone? pids) quick)
          "a parent that lost its line to the child opens it again, and the child is asked to go")
  (os/proc-wait parent)
  (assert (not (string/find "Stop request for child failed" (parent-log))) "the request arrives")
  (assert (not (string/find "did not exit" (parent-log))) "and nobody is killed")
  (end-suite)

  (start-suite :stop-undelivered)
  (lay-out)
  (def parent (raise-herd))
  (def pids (herd))
  (sigstop (first pids))
  (call (ports :parent) psk/parent :stop)
  (assert (eventually |(string/find "Stop request for child failed" (parent-log)) quick)
          "a stop asked of a child that cannot answer fails")
  (sigcont (first pids))
  (assert (eventually |(gone? pids) quick)
          "and the child is asked by SIGTERM instead, and goes long before its budget")
  (os/proc-wait parent)
  (assert (string/find "Asked child to go by SIGTERM instead" (parent-log)))
  (assert (not (string/find "did not exit" (parent-log))) "without being killed")
  (end-suite))

# Three levels: a top Demiurge over the parent, over the child, over its
# peer. The parent stands between, as a Thicket of Thickets under another
# does, and lets the top ask one thing of its own through its door.
(def top-dir (path/join root "top"))

(def top-config
  {:name "top"
   :deploy {:host "localhost" :build-path top-dir
            :release-path (path/join top-dir "_release")
            :data-path (path/join top-dir "data")}
   :runtime {:debug false :log true}
   :mycelium {:psk psk/top
              :nodes {:demiurge {:rpc (at :top) :peers [:parent]}
                      :parent {:rpc (at :middle-door)}}}
   :membrane {:nodes {:demiurge {:rpc (at :top)}}}
   :symbionts {:demiurge {:entry "demiurge.janet" :builder false
                          :autostart [:parent] :builds [:parent]}
               :parent {:entry "demiurge.janet" :shutdown 45
                        :subthicket {:build-path parent-dir :run-peers true
                                     :log (path/join parent-dir "data" "demiurge.log")}}}})

(defn middle-script
  ```
  The parent's Demiurge as a middle one: one operation of its own for its
  parent's door, and one it keeps to itself.
  ```
  [dir]
  (string/replace "(>update :rpc (update-rpc rpc-funcs))"
                  (string "(>update :rpc (update-rpc (merge rpc-funcs @{:hello (fn [&] :hi) :secret (fn [&] :kept)})))\n"
                          "        (>put :door/operations [:hello])")
                  (demiurge-script dir)))

(defn lay-out-three []
  (lay-out)
  (each d [top-dir (path/join top-dir "data")] (os/mkdir d))
  (spit (path/join parent-dir "demiurge.janet") (middle-script parent-dir))
  (spit (path/join top-dir "demiurge.janet") (demiurge-script top-dir))
  (spit (path/join top-dir "conf.jdn") (string/format "%j" top-config)))

(defn raise-three
  "Raises the top, which raises the parent, which raises the child and its peer."
  []
  (def top (spawn-demiurge top-dir))
  (assert (eventually |(up? (ports :top))) "the top rises")
  (call (ports :top) psk/top :run-peers)
  (assert (eventually |(up? (ports :middle-door)) 30) "and raises the parent, which opens the top's door")
  (assert (eventually |(up? (ports :sleeper)) 30)
          "which raises the child when asked, and the child its own peer")
  top)

(defn top-log [] (string (get logs top-dir "")))

(start-suite :three-levels)
(lay-out-three)
(def top (raise-three))
(def middle-psk (subthicket/psk psk/top :parent))
(assert (= :hi (call (ports :middle-door) middle-psk :hello))
        "the parent's door carries what it names for the top in :door/operations")
(assert (match (call (ports :middle-door) middle-psk :secret) [:failed _] true)
        "and nothing else of its own")
(assert (match (call (ports :middle-door) middle-psk :state) [:running _ peers] (index-of :child peers))
        "the top sees the parent holding the child")
(def pids [(pid-of (path/join parent-dir "pid")) ;(herd)])
(kill (pid-of (path/join top-dir "pid")))
(os/proc-wait top)
(assert (eventually |(gone? pids) quick)
        "a killed top takes the whole tree with it: parent, child and peer")
(assert (all-down?))
(lay-out-three)
(def top (raise-three))
(def pids [(pid-of (path/join parent-dir "pid")) ;(herd)])
(call (ports :top) psk/top :stop)
(assert (eventually |(gone? pids) quick) "stopping the top stops every level beneath it")
(assert (= 0 (os/proc-wait top)) "and the top exits cleanly")
(assert (not (string/find "did not exit" (top-log))) "with nobody killed on the way")
(assert (string/find "parent generation 1 exited: 0" (top-log)) "the parent left by itself")
(end-suite)

# A release that reads the configuration again, asked of the child through
# its parent's door as a ToT asks it: the peer is stopped under the key it
# holds and raised under the new one, and nobody is killed for it.
(def psk/new "new-psk-new-psk-new-psk-new-psk-")

(defn child-log [] (slurp (path/join child-dir "data" "demiurge.log")))

(defn finished
  "The receipt of the child's operation `id` once it has ended, asked through the door."
  [door-psk id]
  (var receipt nil)
  (eventually |(do (set receipt (call (ports :door) door-psk :operation id))
                   (index-of (get receipt :status) [:completed :failed]))
              30)
  receipt)

(start-suite :reconfigure)
(lay-out)
(os/mkdir (path/join child-dir "_release"))
(def parent (raise-herd))
(def door-psk (subthicket/psk psk/parent :child))
(def first-sleeper (get (herd) 1))
(spit (path/join child-dir "conf.jdn")
      (string/format "%j" (merge child-config
                                 {:mycelium (merge (child-config :mycelium) {:psk psk/new})})))
(def plain (call (ports :door) door-psk :release))
(assert (= :completed ((finished door-psk (plain :id)) :status)) "a plain release completes")
(assert (= :pong (call (ports :sleeper) psk/child :ping))
        "and leaves the peer under the key its Demiurge started with")
(def receipt (call (ports :door) door-psk :release "reconfigure"))
(assert (= :accepted (receipt :status)) "a release reading the configuration again is accepted")
(assert (= :completed ((finished door-psk (receipt :id)) :status)) "and completes")
(assert (eventually |(= :pong (call (ports :sleeper) psk/new :ping)))
        "the peer is raised under the new key")
(assert (match (call (ports :sleeper) psk/child :ping) [:failed _] true) "and refuses the old")
(assert (not= first-sleeper (get (herd) 1)) "a new process")
(assert (match (call (ports :child) psk/new :state) [:running _ _] true)
        "the child's own door takes the new key")
(assert (match (call (ports :child) psk/child :state) [:failed _] true) "and refuses the old")
(assert (not (string/find "did not exit" (child-log))) "nobody is killed on the way")
(assert (not (string/find "could not connect" (child-log))) "and every peer is reached")
(def second-sleeper (get (herd) 1))
(spit (path/join child-dir "conf.jdn")
      (string/format "%j" (merge child-config
                                 {:mycelium (merge (child-config :mycelium) {:psk psk/new})
                                  :deploy (merge (child-config :deploy)
                                                 {:release-path (path/join child-dir "elsewhere")})})))
(def asked (call (ports :door) door-psk :release :reconfigure))
(def refused (finished door-psk (get asked :id)))
(assert (= :failed (refused :status)) "a configuration changing the Demiurge's own paths is refused")
(assert (string/find "release-path" (refused :failure)) "naming what only a restart changes")
(assert (= second-sleeper (get (herd) 1)) "before anything is stopped")
(assert (= :pong (call (ports :sleeper) psk/new :ping)) "so the peer goes on answering")
(def pids (herd))
(call (ports :parent) psk/parent :stop)
(assert (eventually |(gone? pids) quick) "and the herd still goes when asked")
(os/proc-wait parent)
(assert (not (string/find "did not exit" (parent-log))) "without anyone killed")
(end-suite)

# A Demiurge whose membrane names another address than its mycelium listens
# on both: its operators on the one, its peers on the other.
(defn door-config
  "The child's configuration with its door at `door`, its mycelium at `mycelium` under `psk`."
  [door &opt mycelium psk]
  (default mycelium (at :child))
  (default psk psk/child)
  (merge child-config
         {:mycelium {:psk psk
                     :nodes {:demiurge {:rpc mycelium :peers [:sleeper]}
                             :sleeper {:rpc (at :sleeper) :peers []}}}
          :membrane {:nodes {:demiurge {:rpc door}}}
          :handles {:dmc {:entry "dmc.janet" :reaches :demiurge}}}))

(defn call-at
  "Calls `method` at the address `url` with `psk`, or returns the failure."
  [url psk method & args]
  (def [host port] (server/host-port url))
  (def [ok answer]
    (protect
      (def c (rpc/client host port "test" psk))
      (defer (:close c) (ev/with-deadline 5 (method c ;args)))))
  (if ok answer [:failed answer]))

(defn answers? [url psk] (= :pong (call-at url psk :ping)))
(defn refuses? [url psk] (match (call-at url psk :ping) [:failed _] true))

(defn write-child [config]
  (spit (path/join child-dir "conf.jdn") (string/format "%j" config)))

(defn raise-child
  "Raises the child by itself from `config`, and waits for its door."
  [config]
  (lay-out)
  (os/mkdir (path/join child-dir "_release"))
  (write-child config)
  (def child (spawn-demiurge child-dir))
  (def door (get-in config [:membrane :nodes :demiurge :rpc]))
  (assert (eventually |(answers? door psk/child)) "the door answers its operators")
  child)

(defn own-log [] (string (get logs child-dir "")))

(start-suite :demiurge-door-config)
(defn door-of [config]
  (demiurge/door ((=<> (=>symbiont/initial-state :demiurge)
                       (>update :rpc (update-rpc rpc-funcs))) config)))
(assert (= (at :operators) (get-in (door-of (door-config (at :operators))) [:rpc :url]))
        "a membrane naming another address is a door")
(assert (nil? (door-of child-config)) "one naming the mycelium's is none")
(assert (nil? (door-of (merge child-config {:membrane {:nodes {}}}))) "nor is a membrane without the Demiurge")
(assert (nil? (door-of (door-config "unix:/tmp/a.sock" "unix:/tmp/a.sock"))) "one socket is one listener")
(assert (door-of (door-config (at :operators) "unix:/tmp/a.sock")) "a socket and a port are two")
(end-suite)

(start-suite :demiurge-door)
(def config (door-config (at :operators)))
(def child (raise-child config))
(assert (eventually |(answers? (at :child) psk/child)) "and the mycelium its peers")
(assert (refuses? (at :operators) psk/parent) "the door refuses another key")
(assert (refuses? (at :child) psk/parent) "and so does the mycelium")
(assert (= (call-at (at :child) psk/child :state) (call-at (at :operators) psk/child :state))
        "both answer the same")
(def handle ((=>handle/initial-state :dmc) config))
(assert (= (at :operators) (handle :rpc)) "a handle built as ever is given the door")
(assert (= (call-at (at :child) psk/child :state) (call-at (handle :rpc) (handle :psk) :state))
        "and is answered there")

(call-at (at :operators) psk/child :run-peers)
(assert (eventually |(answers? (at :sleeper) psk/child)) "peers are raised through the door")
(defn ended
  "The receipt of operation `id` once it has ended, asked at the door with `psk` or `other`."
  [id psk other]
  (var receipt nil)
  (eventually |(do (set receipt (call-at (at :operators) psk :operation id))
                   (when (match receipt [:failed _] true)
                     (set receipt (call-at (at :operators) other :operation id)))
                   (index-of (get receipt :status) [:completed :failed])) 30)
  receipt)
(write-child (door-config (at :operators) (at :child) psk/new))
(def asked (call-at (at :operators) psk/child :release :reconfigure))
(assert (= :completed (get (ended (get asked :id) psk/new psk/child) :status))
        "a release with a new key, asked at the door, completes")
(assert (answers? (at :operators) psk/new) "the door takes the new key")
(assert (answers? (at :child) psk/new) "with the mycelium")
(assert (refuses? (at :operators) psk/child) "the door refuses the old")
(assert (refuses? (at :child) psk/child) "and so does the mycelium")
(assert (eventually |(answers? (at :sleeper) psk/new)) "the peer is raised under the new one")

(write-child (door-config (at :elsewhere) (at :child) psk/new))
(def asked (call-at (at :operators) psk/new :release :reconfigure))
(def refused (ended (get asked :id) psk/new psk/new))
(assert (= :failed (get refused :status)) "a door elsewhere is refused")
(assert (string/find "membrane/rpc" (string (get refused :failure))) "naming what only a restart changes")
(assert (answers? (at :operators) psk/new) "and the door stays where it was")

(assert (= :ok (call-at (at :operators) psk/new :stop)) "the door takes a stop")
(assert (= 0 (os/proc-wait child)) "and the Demiurge exits cleanly")
(assert (not (some up? [(ports :operators) (ports :child) (ports :sleeper)])) "leaving nothing listening")
(end-suite)

(start-suite :demiurge-one-listener)
(def child (raise-child child-config))
(call (ports :child) psk/child :stop)
(assert (= 0 (os/proc-wait child)))
(assert (= 1 (length (string/find-all "Starting demiurge" (own-log)))) "one address is listened on once")
(assert (not (string/find "demiurge door" (own-log))) "and there is no door")
(end-suite)

(unless (= :windows (os/which))
  # A socket's path is at most 103 bytes, and its folder its owner's alone.
  (def sockets (string "/tmp/twm-door-" (os/getpid)))
  (os/mkdir sockets)
  (os/chmod sockets 8r700)
  (defn socket [name] (string "unix:" sockets "/" name ".sock"))
  (start-suite :demiurge-door-sockets)
  (each [door mycelium] [[(at :operators) (socket "mycelium")]
                         [(socket "door") (at :child)]
                         [(socket "door") (socket "mycelium")]]
    (def child (raise-child (door-config door mycelium)))
    (assert (eventually |(answers? mycelium psk/child)) (string "the mycelium answers at " mycelium))
    (assert (refuses? door psk/parent) (string "the door at " door " refuses another key"))
    (call-at door psk/child :stop)
    (assert (= 0 (os/proc-wait child)) "a stop at the door ends it")
    (assert (empty? (filter |(string/has-suffix? ".sock" $) (os/dir sockets)))
            "and its sockets go with it"))
  (end-suite)
  (rm-tree sockets))

# A child under an account of its own. What the account changes is who may
# touch what, so the words are tried twice: with words that change nothing,
# which every host allows, and with a real account where the host lets us.
(start-suite :account-words)
(def block {:build-path "/srv/child" :conf "/srv/child/other.jdn"
            :environment "/srv/env" :log "/srv/data/demiurge.log"})
(let [command (subthicket/command block)
      bare (subthicket/command {:build-path "/srv/child"})]
  (assert (deep= ["/bin/sh" "-c"] (tuple/slice command 0 2)) "the command is a shell's, which changes the folder")
  (assert (not (string/find "\n" (command 2))) "on one line, as a host's rule must name it")
  (assert (= `cd "$1" && { [ -z "$2" ] || exec 2>>"$2"; } && PATH="$3$PATH" && export PATH && shift 3 && exec env "$@"`
             (command 2))
          "the script is the one a host's rule names")
  (assert (= "/srv/child" (command 4)) "it is given the checkout")
  (assert (= "/srv/data/demiurge.log" (command 5)) "and the log, as a POSIX path on Windows too")
  (assert (= "/srv/env/bin:" (command 6)) "and the environment's bin")
  (assert (deep= ["/srv/env/bin/janet" "/srv/child/demiurge.janet"] (tuple/slice command -3))
          "it ends with the environment's Janet running the checkout's Demiurge")
  (assert (index-of "CONF=/srv/child/conf.jdn" bare) "the configuration is the checkout's unless named")
  (assert (index-of "CONF=/srv/child/other.jdn" command) "it names the configuration")
  (assert (index-of "JANET_PATH=/srv/env" command) "and the environment")
  (assert (index-of (string supervised/variable "=1") command) "and that the child is supervised")
  (assert (deep= command (subthicket/command (merge block {:account ["doas" "-u" "x"]})))
          "the words of the account are not part of it")
  (assert (= "" (bare 5)) "a child without a :log opens none")
  (assert (not (some |(string/has-prefix? "JANET_PATH=" $) bare)) "nor is one without an :environment given any"))
(assert (nil? (subthicket/account block)) "a child that names no account has none")
(each wrong [[] [""] "doas" [:doas] {:user "x"}]
  (assert-error (string/format "an :account of %j is refused" wrong)
                (subthicket/account (merge block {:account wrong}))))
(if (= :windows (os/which))
  (let [[ok err] (protect (subthicket/account (merge block {:account ["env"]})))]
    (assert (not ok) "on Windows every :account is refused")
    (assert (string/find "Windows" err) "saying why"))
  (assert (deep= ["env"] (subthicket/account (merge block {:account ["env"]}))) "elsewhere the words are taken"))
(end-suite)

(unless (= :windows (os/which))
  (def place
    "Where these thickets stand: short, for their sockets, and where another account can enter."
    (string "/tmp/twm-account-" (os/getpid)))
  (defn in-place [& parts] (string/join [place ;parts] "/"))
  (def door-url (string "unix:" (in-place "doors" "child.sock")))
  (def door-key (subthicket/psk psk/parent :child))
  (def quiet (file/open "/dev/null" :w))

  (defn runs?
    "Whether `command` succeeds, whatever it says."
    [command]
    (zero? (os/execute command :p {:out quiet :err quiet})))

  (defn said
    "What `command` writes to stdout."
    [command]
    (def p (os/spawn command :p {:out :pipe :err quiet}))
    (def out (:read (p :out) :all))
    (os/proc-wait p)
    (string (or out "")))

  (defn lay-out-account
    ```
    A parent and a child that runs by the words `account`. The child's
    folder is made by the account and closed to everyone else; the parent's
    is closed to the account. The child's environment has a `doas` and a
    `chmod` of its own, which say so when they are run.
    ```
    [account shutdown]
    (os/mkdir place)
    (os/chmod place 8r777)
    (def staged (in-place "staged"))
    (def child (in-place "child"))
    (def parent (in-place "parent"))
    (each d [staged parent (in-place "parent" "data") (in-place "doors")
             (in-place "staged" "data") (in-place "staged" "env") (in-place "staged" "env" "bin")]
      (os/mkdir d))
    (os/chmod parent 8r700)
    # A socket made here takes this folder's group, which is the parent's.
    (assert (runs? ["chmod" "2773" (in-place "doors")]))
    (assert (runs? ["cp" "-r" twm-source (in-place "staged" "twm")]))
    (def far (string/replace-all "\\" "/" (path/relpath child-dir twm-source)))
    (defn near [script] (string/replace-all (string "(import " far) "(import ./twm" script))
    (spit (in-place "staged" "demiurge.janet") (near (demiurge-script child-dir)))
    (spit (in-place "staged" "sleeper.janet")
          (string "(spit \"told\" (string/format \"%j\" (os/getenv \"TWM_PARENT\")))\n"
                  (near (sleeper-script child-dir))))
    (spit (in-place "staged" "conf.jdn")
          (string/format "%j" (merge child-config
                                     {:deploy {:host "localhost" :build-path child
                                               :release-path (string child "/_release")
                                               :data-path (string child "/data")}})))
    (each f (os/dir (dyn *syspath*))
      (unless (= "bin" f) (os/symlink (path/join (dyn *syspath*) f) (in-place "staged" "env" f))))
    (os/symlink (string/trim (said ["sh" "-c" `command -v "$1"` "sh" (dyn *executable* "janet")]))
                (in-place "staged" "env" "bin" "janet"))
    (each planted ["doas" "chmod"]
      (def file (in-place "staged" "env" "bin" planted))
      (spit file (string "#!/bin/sh\necho " planted " > " (in-place "planted") "\n"))
      (os/chmod file 8r755))
    (assert (runs? [;account "sh" "-c" `umask 077 && cp -R "$1" "$2"` "sh" staged child])
            "the account lays out its own folder")
    (spit (in-place "parent" "demiurge.janet") (demiurge-script parent))
    (spit (in-place "parent" "conf.jdn")
          (string/format "%j"
            (merge parent-config
                   {:deploy {:host "localhost" :build-path parent
                             :release-path (string parent "/_release")
                             :data-path (string parent "/data")}
                    :mycelium {:psk psk/parent
                               :nodes {:demiurge {:rpc (at :parent) :peers [:child]}
                                       :child {:rpc door-url}}}
                    :symbionts (merge (parent-config :symbionts)
                                      {:child {:entry "demiurge.janet" :shutdown shutdown
                                               :subthicket {:build-path child :run-peers true
                                                            :environment (string child "/env")
                                                            :log (string child "/data/demiurge.log")
                                                            :account account}}})})))
    parent)

  (defn clear-account [account]
    (runs? [;account "rm" "-rf" (in-place "child") (in-place "doors" "child.sock")])
    (runs? ["rm" "-rf" place]))

  (defn account-suites
    "What a child raised by the words `account` does; `other?` when they change the account."
    [account other?]
    (def parent-dir (in-place "parent"))
    (defn childs [& parts] (string/trim (said [;account "cat" (in-place "child" ;parts)])))
    (defn herd [] [(scan-number (childs "pid")) (scan-number (childs "sleeper.pid"))])
    # A signal to another account's process is refused, dead or alive, so
    # every question and every signal is the account's own.
    (defn signal [s pid] (runs? [;account "kill" s (string pid)]))
    (defn gone? [pids] (not (some |(signal "-0" $) pids)))
    (defn log-of-parent [] (string (get logs parent-dir "")))
    (defn says? [text] (string/find text (log-of-parent)))
    (defn raise [&opt shutdown]
      (default shutdown 30)
      (lay-out-account account shutdown)
      (def parent (spawn-demiurge parent-dir))
      (assert (eventually |(up? (ports :parent))) "the parent rises")
      (call (ports :parent) psk/parent :run-peers)
      (assert (eventually |(answers? door-url door-key)) "the child rises and its parent reaches it")
      (assert (eventually |(up? (ports :sleeper))) "and the child raises its own peer")
      parent)
    (defn stop [] (call (ports :parent) psk/parent :stop))

    (defer (clear-account account)
      (def parent (raise))
      (def pids (herd))
      (assert (= 8r660 (os/stat (in-place "doors" "child.sock") :int-permissions)) "its door is 0660")
      (assert (refuses? door-url psk/parent) "and refuses the parent's own key")
      (assert (not (os/stat (in-place "parent" "data" "subthickets"))) "no file tells the child its key")
      (assert (= "nil" (childs "told")) "and its peer does not inherit it")
      (assert (string/find "Starting" (childs "data" "demiurge.log")) "it writes its own log")
      (assert (not (os/stat (in-place "planted")))
              "nothing in the child's environment is run by its parent")
      (when other?
        (each file ["pid" "sleeper.pid"]
          (def owner (get (peg/match '(* (thru :s+) (thru :s+) (<- :d+)) (said [;account "ls" "-ln" (in-place "child" file)])) 0))
          (assert (not= owner (string/trim (said ["id" "-u"]))) (string file " was written by another account"))
          (assert (= owner (string/trim (said [;account "id" "-u"]))) "by the child's"))
        (assert (not (runs? [;account "cat" (in-place "parent" "conf.jdn")])) "it cannot read its parent's configuration")
        (assert (not (runs? [;account "ls" (in-place "parent" "data")])) "nor its data")
        (assert (not (runs? ["ls" (in-place "child")])) "nor its parent the child's")
        (def third ["doas" "-n" "-u" "daemon"])
        (when (runs? [;third "true"])
          (def connect (string/format "(net/connect :unix %j)" (in-place "doors" "child.sock")))
          (def janet (in-place "staged" "env" "bin" "janet"))
          (assert (runs? [janet "-e" connect]) "the parent's account connects to the door")
          (assert (not (runs? [;third janet "-e" connect])) "a third account does not")))
      (stop)
      (assert (eventually |(gone? pids) quick) "stopping the parent ends the child and its peer")
      (assert (= 0 (os/proc-wait parent)) "and the parent exits cleanly")
      (assert (says? "child generation 1 exited: 0") "the child left by itself")
      (assert (not (says? "did not exit")) "nobody was killed"))

    (defer (clear-account account)
      (def parent (raise))
      (def [first-child first-sleeper] (herd))
      (signal "-KILL" first-child)
      (assert (eventually |(gone? [first-child first-sleeper]) quick) "a killed child's peer leaves")
      (assert (eventually |(let [[c s] (herd)]
                             (and c s (not= c first-child) (not= s first-sleeper) (up? (ports :sleeper)))) 60)
              "and the child comes back whole")
      (def pids (herd))
      (kill (pid-of (in-place "parent" "pid")))
      (os/proc-wait parent)
      (assert (eventually |(gone? pids) quick) "a killed parent's child leaves, and its peer with it"))

    (defer (clear-account account)
      (def parent (raise))
      (def pids (herd))
      (signal "-STOP" (first pids))
      (stop)
      (assert (eventually |(says? "Asked child to go by SIGTERM instead") quick)
              "a child that cannot answer is asked by SIGTERM")
      (signal "-CONT" (first pids))
      (assert (eventually |(gone? pids) quick) "and goes")
      (os/proc-wait parent)
      (assert (not (says? "did not exit")) "without being killed"))

    (defer (clear-account account)
      (def parent (raise 3))
      (def pids (herd))
      (signal "-STOP" (first pids))
      (stop)
      (assert (eventually |(gone? pids) quick) "a child that hangs is ended when its budget is over")
      (os/proc-wait parent)
      (assert (says? "did not exit") "by its parent")
      (assert (not (says? "Cannot end")) "whose signal arrived")))

  (start-suite :account-same)
  (account-suites ["env"] false)
  (end-suite)

  (start-suite :account-other)
  (def other ["doas" "-n" "-u" "nobody"])
  (def [ran kept]
    (protect (do (def p (os/spawn [;other "env"] :pe
                                  (merge (os/environ) {subthicket/variable "told" :out :pipe :err quiet})))
                 (def out (string (or (:read (p :out) :all) "")))
                 (os/proc-wait p)
                 (string/find (string subthicket/variable "=told") out))))
  (if (and ran kept)
    (account-suites other true)
    (print "skipped: this host does not let doas run a command as nobody with "
           subthicket/variable " kept"))
  (end-suite)
  (file/close quiet))

(rm-tree root)
