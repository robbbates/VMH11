/* puff.h
  Copyright (C) 2002-2013 Mark Adler, all rights reserved
  version 2.3, 21 Jan 2013

  This software is provided 'as-is', without any express or implied
  warranty.  In no event will the author be held liable for any damages
  arising from the use of this software.

  Permission is granted to anyone to use this software for any purpose,
  including commercial applications, and to alter it and redistribute it
  freely, subject to the following restrictions:

  1. The origin of this software must not be misrepresented; you must not
     claim that you wrote the original software. If you use this software
     in a product, an acknowledgment in the product documentation would be
     appreciated but is not required.
  2. Altered source versions must be plainly marked as such, and must not be
     misrepresented as being the original software.
  3. This notice may not be removed or altered from any source distribution.

  Mark Adler    madler@alumni.caltech.edu
 */

/* THIS IS AN ALTERED VERSION of puff.h, changed for VMH11 in January 2027 together with puff.c, which says how.

   puff unpacks what "deflate" has packed. It gives 0 if all is well, 2 if what it reads ends too early, and a number below 0 if that is damaged.
   The program that uses it has the other two: */
int puff(void);
int puff_take(unsigned char *to, int room);             /* the next packed bytes, as many as there is room for. It gives how many, and 0 at the end */
void puff_give(const unsigned char *from, int n);       /* the next bytes that are unpacked */
