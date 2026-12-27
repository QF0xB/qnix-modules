# Compiles extra spelling words into spell/en.utf-8.add.spl for the Neovim
# runtimepath. nvf's extraSpellWords does the same but runs nvim with the
# sandbox's missing HOME, where Neovim 0.13 exits 1 because it cannot create
# its log directory.
{
  lib,
  neovim-unwrapped,
  runCommand,
  words,
}:

runCommand "qnix-nvf-spellfile"
  {
    nativeBuildInputs = [ neovim-unwrapped ];
    passAsFile = [ "words" ];
    words = lib.concatLines words;
  }
  ''
    export HOME="$TMPDIR"
    mkdir -p "$out/spell"
    cp "$wordsPath" "$TMPDIR/en.utf-8.add"
    nvim --headless --clean \
      --cmd "mkspell $out/spell/en.utf-8.add.spl $TMPDIR/en.utf-8.add" -Es -n
  ''
