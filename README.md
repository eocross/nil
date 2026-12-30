# js dont use this please lol
anyways usage:
``
nil [filename] (any other arguments will be unused)
``

| Command | Description | Usage |
| ------- | ----------- | ----- |
| m | Moves your cursor to the coordinates you give it | m [line number]:[char number] |
| i | Puts the text you write in the place of your cursor | i [text] |
| d | Deletes the character infront of your cursor | d |
| n | Puts a newline in the place of your cursor | n |
| p | Prints the text with your cursor marked as !YOU ARE HERE! | p |
| w | Writes the text to a file (even if nothing changed) | w |
| q | Quit this bs editor | q |

You can combine commands that do not require additional arguments e.g. dwq is valid

Example of usage:

```
nil love_letter.txt
i Ffuck you
p
m 0:1
dwq
```
