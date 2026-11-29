
{%REGION zero}

//======================================================================
//
//	zero, 128x256@8, 
//	+ bitmap not compressed
//	Total size: 32768 = 32768
//
//	Time-stamp: 2026-11-29, 16:38:20
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_ZERO_INC}
{$DEFINE GRIT_ZERO_INC}

const zeroBitmapLen = 32768;
      zeroBitmapMax = 8192;
var zeroBitmap: array [0..8191] of LongWord; cvar; external;

{$ENDIF GRIT_ZERO_INC}

{%ENDREGION zero}
