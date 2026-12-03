complete --keep-order --exclusive --command mo --arguments '(mo cmp fish -- (commandline --current-process --tokenize --cut-at-cursor) "$(commandline --current-token --tokenize)")'
