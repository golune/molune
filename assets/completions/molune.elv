var molune-completing = $false
var molune-matcher = $edit:match-prefix~
if (has-key $edit:completion:matcher argument) {
	set molune-matcher = $edit:completion:matcher[argument]
} elif (has-key $edit:completion:matcher '') {
	set molune-matcher = $edit:completion:matcher['']
}

set edit:completion:matcher[argument] = {|seed|
	if $molune-completing {
		set molune-completing = $false
		each {|_| put $true }
	} else {
		$molune-matcher $seed
	}
}

set edit:completion:arg-completer[molune] = {|@words|
	var cands = [(molune --completion=elvish -- $@words | from-lines)]
	put $@cands
	set molune-completing = (> (count $cands) 0)
}
