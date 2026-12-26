Output docs/demo.gif
Set Shell bash
Set FontSize 18
Set Width 1200
Set Height 620
Set Padding 24
Set Theme "Catppuccin Mocha"
Set TypingSpeed 45ms

Hide
Type "export PATH=$HOME/.blood/bin:$PATH"
Enter
Type "blood build coag.cli.main -o coag"
Enter
Sleep 30s
Type "clear"
Enter
Show

Type "./coag run --seed 3232301066 --execs 256 --workers 2 --ledger ledger.jsonl"
Enter
Sleep 3s

Type "./coag corpus cmin --dir .coag/corpus"
Enter
Sleep 2s

Type "./coag replay bt1_12_coag-example_7204577530465901098_365985663_1439981972"
Enter
Sleep 2s
