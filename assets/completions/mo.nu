def "nu-complete mo" [place: record] {
	let words = $place.command | each {|word|
		let q = ($word | str substring 0..<1)
		if $q not-in ['"' "'" "`"] { return $word }

		let quoted = if ($word | str ends-with $q) { $word } else { $word + $q }
		try { $quoted | from nuon } catch {
			let close = if $q == '"' { '(?<!\\)"' } else { $q }
			$word | str substring 1.. | str replace --regex $close ""
		}
	}
	^mo cmp nu -- ...$words | lines | split column (char tab) value description
}

@complete "nu-complete mo"
export extern main [...args: string]
