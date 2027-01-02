# Programs by other people, for the RISC-V

[`docs/riscv.md`](../../../../docs/riscv.md) says how they are used. Each `.RV` goes into the card's folder `C`, and stands beside its source. `python3 tools/build_riscv.py` makes them all.

| | Whose | What is changed |
|---|---|---|
| [`2048/`](2048) | [Maurits van der Schee](https://github.com/mevdschee/2048.c), at `6e6255c` | The screen and the keys. The rules are as they were, and `2048 test` tries them |
| [`qr/`](qr) | `qrcodegen.c` and `.h` by [Project Nayuki](https://github.com/nayuki/QR-Code-generator), at `9a217d4`. `QR.C` is ours | Nothing |
| [`c4/`](c4) | [Robert Swierczek](https://github.com/rswier/c4), at `2feb8c0`. `NIM.C` is ours | Each place has `VMH11:` beside it. **GNU General Public License, version 2:** [`c4/README.md`](c4/README.md) |
| [`unzip/`](unzip) | `puff.c` by [Mark Adler, in zlib](https://github.com/madler/zlib/tree/develop/contrib/puff), at `3a4e515`. `UNZIP.C` is ours | It reads and writes in pieces, so that a file may be larger than the memory. Each place has `VMH11:` beside it |

## Their words

**2048** and **the QR codes** are under the MIT licence. [`2048/LICENSE`](2048/LICENSE) and [`qr/LICENSE.txt`](qr/LICENSE.txt) have all of it:

> The MIT License (MIT). Copyright (c) 2024 Maurits van der Schee. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction [...]

> Copyright (c) Project Nayuki. (MIT License). Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction [...]

**puff** is under zlib's licence, which stands in [`unzip/puff.h`](unzip/puff.h) and has to stay there:

> This software is provided 'as-is', without any express or implied
> warranty.  In no event will the author be held liable for any damages
> arising from the use of this software.
>
> Permission is granted to anyone to use this software for any purpose,
> including commercial applications, and to alter it and redistribute it
> freely, subject to the following restrictions:
>
> 1. The origin of this software must not be misrepresented; you must not
> claim that you wrote the original software. If you use this software
> in a product, an acknowledgment in the product documentation would be
> appreciated but is not required.
> 2. Altered source versions must be plainly marked as such, and must not be
> misrepresented as being the original software.
> 3. This notice may not be removed or altered from any source distribution.
>
> Mark Adler    madler@alumni.caltech.edu
>
