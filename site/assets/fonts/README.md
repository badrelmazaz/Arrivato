# The typeface

The site is set in Jost, a geometric typeface by Owen Earl, after the German sans serifs of the 1920s. The site loads nothing from other servers, so the font files are kept here and served from the site's own address.

| File | From | Version | License | SHA-256 |
| --- | --- | --- | --- | --- |
| `jost-latin-wght-normal.woff2` | `files/` in the [@fontsource-variable/jost](https://www.npmjs.com/package/@fontsource-variable/jost) package on npm | 5.3.1 | [SIL Open Font License 1.1](OFL.txt) | `7726a5cd6f3c0e876c028ea2a643d45f7aad4b0f164b70966c669f4a4668f4b9` |
| `jost-latin-ext-wght-normal.woff2` | the same | 5.3.1 | the same | `312ef2b80cefd8d6fd0e8553536862e7103f80be117a5aeba333dac68e4c0a6a` |

Both hold every weight from 100 to 900 in one file. The first covers English and Western European text. The second adds the letters of Polish and other Central European languages; a browser downloads it only when a page uses one of them.

To update them, download the package, check it against the checksum npm publishes, copy the two files here and update this table. `layouts/_partials/head.html` names the files and the characters each one covers.
