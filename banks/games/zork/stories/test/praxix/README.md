# Praxix

Praxix is a test story for the Z-machine, version 5, by Andrew Plotkin (Zarf) and Dannii Willis. `tools/test_zork.py`
types `all` and holds its text to Frotz's: every test passes but multi-level undo. The Standard does not ask for that,
and the ROM keeps one level of UNDO.

| File | What it is |
|---|---|
| `praxix.inf` | Its source, in Inform 6 |
| `praxix.z5` | The story built from it, as it comes in the archive, not changed by a byte |

Both came from [ifarchive.org](https://ifarchive.org/if-archive/infocom/interpreters/tools/praxix.zip), in
`praxix.zip`, whose SHA-256 is `c654d656fb426ae1b386e5ab9c44cc5062eade4a8c3bce69c9e61191221501ad`.

## Its licence

The first lines of `praxix.inf` say:

```
! Praxix - a Z-Machine unit test
! by Zarf and Dannii
! Public domain, but please share your changes so we can improve the tests

! The indirect test is Copyright (C) 2003, Amir Karger
```

The indirect test is CZECH's, and CZECH's licence lets it be passed on as long as the licence stays with it: it is
in [`../czech/README.txt`](../czech/README.txt). Nothing here is changed.
