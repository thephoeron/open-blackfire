;; Copyright (c) 2022--2026, "the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com>
;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;; BLACKFIRE is another name for the OPEN-BLACKFIRE system: loading it
;;; loads OPEN-BLACKFIRE and nothing else.

(asdf:defsystem "blackfire"
  :name "BLACKFIRE"
  :description "Vendor-agnostic quantum computing framework for Common Lisp."
  :author "\"the Phoeron\" Colin J.E. Lupton"
  :source-control (:git "https://github.com/thephoeron/open-blackfire.git")
  :bug-tracker "https://github.com/thephoeron/open-blackfire/issues/"
  :mailto "thephoeron@protonmail.com"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ("open-blackfire"))
