;;;; benchmarks/machine.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; What a run of the benchmark says about the machine, the Lisp and the libraries. It names
;;;; neither the computer nor its user.

(in-package #:blackfire/benchmarks)

(defun first-line (string)
  "The first line of STRING, without white space at its ends and in ASCII."
  (let* ((trimmed (string-trim '(#\Space #\Tab #\Return #\Newline) string))
         (end (position-if (lambda (character) (find character '(#\Return #\Newline))) trimmed)))
    (substitute-if #\? (lambda (character) (> (char-code character) 126))
                   (subseq trimmed 0 end))))

(defun program-line (&rest command)
  "The first line that COMMAND prints, or NIL when it fails or prints nothing."
  (let ((line (ignore-errors
               (first-line (uiop:run-program command :output :string :error-output nil)))))
    (if (equal line "") nil line)))

(defun windows-value (class property)
  "PROPERTY of CLASS as Windows' own inventory gives it, or NIL."
  (program-line "powershell" "-NoProfile" "-NonInteractive" "-Command"
                (format nil "(Get-CimInstance ~A | Select-Object -First 1).~A" class property)))

(defun file-value (path key)
  "What follows the colon in the first line of the file PATH that starts with KEY, or NIL."
  (ignore-errors
   (with-open-file (stream path)
     (loop for line = (read-line stream nil)
           while line
           when (uiop:string-prefix-p key line)
             return (first-line (subseq line (1+ (position #\: line))))))))

(defun machine ()
  "A property list on the processor, its number of logical cores, the memory and the
operating system."
  (if (uiop:os-windows-p)
      (list :processor (windows-value "Win32_Processor" "Name")
            :logical-cores (uiop:getenv "NUMBER_OF_PROCESSORS")
            :memory (windows-value "Win32_ComputerSystem" "TotalPhysicalMemory")
            :system (windows-value "Win32_OperatingSystem" "Caption"))
      (list :processor (or (file-value "/proc/cpuinfo" "model name")
                           (program-line "sysctl" "-n" "machdep.cpu.brand_string"))
            :logical-cores (program-line "getconf" "_NPROCESSORS_ONLN")
            :memory (or (file-value "/proc/meminfo" "MemTotal")
                        (program-line "sysctl" "-n" "hw.memsize"))
            :system (program-line "uname" "-sr"))))

(defun file-first-line (path)
  "The first line of the file PATH, or NIL when there is none."
  (ignore-errors (with-open-file (stream path) (first-line (read-line stream)))))

(defun packed-commit (git name)
  "The commit that the file packed-refs in the folder GIT gives the ref NAME, or NIL."
  (ignore-errors
   (with-open-file (stream (merge-pathnames "packed-refs" git))
     (loop for line = (read-line stream nil)
           while line
           when (string= name (first-line (subseq line (min (length line) 41))))
             return (subseq line 0 40)))))

(defun folder-at (name folder)
  "The folder that git calls NAME in a file: a path of its own, or one from FOLDER on."
  (uiop:ensure-directory-pathname
   (uiop:merge-pathnames* (uiop:parse-native-namestring name :ensure-directory t) folder)))

(defun git-folders (folder)
  "The folder where git keeps what is checked out in FOLDER, and the one that holds the branches. They
are both FOLDER's .git in a clone. In a linked worktree .git is a file that names the first, and that one
names the second in its file commondir."
  (let* ((link (file-first-line (merge-pathnames ".git" folder)))
         (git (if (and link (uiop:string-prefix-p "gitdir: " link))
                  (folder-at (subseq link 8) folder)
                  (merge-pathnames ".git/" folder)))
         (common (file-first-line (merge-pathnames "commondir" git))))
    (values git (if common (folder-at common git) git))))

(defun commit (folder)
  "The commit that is checked out in FOLDER, or NIL when it is no clone of a git repository and no
worktree of one."
  (multiple-value-bind (git common) (git-folders folder)
    (let ((head (file-first-line (merge-pathnames "HEAD" git))))
      (cond ((null head) nil)
            ((uiop:string-prefix-p "ref: " head)
             (let ((name (subseq head 5)))
               (or (file-first-line (merge-pathnames name common))
                   (packed-commit common name))))
            (t head)))))

(defun changed-p (folder)
  "True when Lisp code in FOLDER, a clone of a git repository, differs from the commit that is checked
out. Only Lisp files count, since a run writes its results and pages itself."
  (and (program-line "git" "-C" (uiop:native-namestring folder)
                     "status" "--porcelain" "--untracked-files=no" "--" "*.lisp" "*.asd")
       t))

(defun library (name)
  "The name, version and commit of the system NAME, and :CHANGED when its files differ from that
commit, or NIL when there is no such system."
  (let ((system (asdf:find-system name nil)))
    (when system
      (let ((folder (asdf:system-source-directory system)))
        (append (list name (asdf:component-version system) (commit folder))
                (and (changed-p folder) '(:changed)))))))

(defun timestamp ()
  "The time now in UTC, as 2026-12-23T18:43:02Z."
  (multiple-value-bind (second minute hour day month year)
      (decode-universal-time (get-universal-time) 0)
    (format nil "~4,'0D-~2,'0D-~2,'0DT~2,'0D:~2,'0D:~2,'0DZ" year month day hour minute second)))

(defun lisp-version ()
  "The version of this Lisp, up to the first space, since the rest can name a computer."
  (let ((version (lisp-implementation-version)))
    (subseq version 0 (position #\Space version))))
