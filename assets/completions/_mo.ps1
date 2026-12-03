Register-ArgumentCompleter -Native -CommandName mo -ScriptBlock {
	param($wordToComplete, $commandAst, $cursorPosition)

	$words = @(
		foreach ($element in $commandAst.CommandElements) {
			if ($element.Extent.StartOffset -ge $cursorPosition) { break }
			try { [string]$element.SafeGetValue() } catch { return }
		}
		if ($wordToComplete -eq '') { '' }
	)

	foreach ($cand in (& mo cmp powershell -- @words)) {
		$cand, $help = $cand.Split("`t", 2)
		if (-not $help) { $help = $cand }
		$text = "'" + $cand.Replace("'", "''") + "'"
		[System.Management.Automation.CompletionResult]::new($text, $cand, 'ParameterValue', $help)
	}
}
