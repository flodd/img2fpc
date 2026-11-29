
{%REGION font_16x16}

//======================================================================
//
//	font_16x16, 64x512@8, 
//	+ bitmap not compressed
//	Total size: 32768 = 32768
//
//	Time-stamp: 2026-11-29, 16:38:17
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_FONT_16X16_INC}
{$DEFINE GRIT_FONT_16X16_INC}

const font_16x16BitmapLen = 32768;
      font_16x16BitmapMax = 8192;
var font_16x16Bitmap: array [0..8191] of LongWord; cvar; external;

{$ENDIF GRIT_FONT_16X16_INC}

{%ENDREGION font_16x16}
