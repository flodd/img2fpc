
{%REGION flyer}

//======================================================================
//
//	flyer, 64x64@4, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 2048 = 2560
//
//	Time-stamp: 2026-11-29, 16:38:17
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_FLYER_INC}
{$DEFINE GRIT_FLYER_INC}

const flyerBitmapLen = 2048;
      flyerBitmapMax = 512;
var flyerBitmap: array [0..511] of LongWord; cvar; external;

const flyerPalLen = 512;
      flyerPalMax = 256;
var flyerPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_FLYER_INC}

{%ENDREGION flyer}
