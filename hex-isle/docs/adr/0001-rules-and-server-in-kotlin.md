# Rules and phone server together in Kotlin

The rules, the saved game and the server for the phones are one Kotlin part inside the APK. GDScript only draws the table and takes its touches. The table gets a text with what everybody may see, so a secret hand never reaches the code that draws.

The rules were GDScript before. We moved them instead of keeping a copy, because two rule engines would drift apart. The price: the table cannot run without Kotlin. On the Mac its tests start the same Kotlin on Java, beside Godot, one line in and one line out. A stand-in that imitates the rules would have been the second copy again.
