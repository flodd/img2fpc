
{%REGION font_si}

//======================================================================
//
//	font_si, 64x128@8, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 8192 = 8704
//
//	Time-stamp: 2026-11-29, 16:38:18
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_FONT_SI_INC}
{$DEFINE GRIT_FONT_SI_INC}

const font_siBitmapLen = 8192;
      font_siBitmapMax = 2048;
var font_siBitmap: array [0..2047] of LongWord; cvar; external;

const font_siPalLen = 512;
      font_siPalMax = 256;
var font_siPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_FONT_SI_INC}

{%ENDREGION font_si}
