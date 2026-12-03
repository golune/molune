var mo-completing = $false
var mo-matcher = $edit:match-prefix~
if (has-key $edit:completion:matcher argument) {
	set mo-matcher = $edit:completion:matcher[argument]
} elif (has-key $edit:completion:matcher '') {
	set mo-matcher = $edit:completion:matcher['']
}

set edit:completion:matcher[argument] = {|seed|
	if $mo-completing {
		set mo-completing = $false
		each {|_| put $true }
	} else {
		$mo-matcher $seed
	}
}

set edit:completion:arg-completer[mo] = {|@words|
	var cands = [(mo cmp elvish -- $@words | from-lines)]
	put $@cands
	set mo-completing = (> (count $cands) 0)
}
