
{%REGION crono}

//======================================================================
//
//	crono, 256x128@8, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 32768 = 33280
//
//	Time-stamp: 2026-11-29, 16:38:18
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_CRONO_INC}
{$DEFINE GRIT_CRONO_INC}

const cronoBitmapLen = 32768;
      cronoBitmapMax = 8192;
var cronoBitmap: array [0..8191] of LongWord; cvar; external;

const cronoPalLen = 512;
      cronoPalMax = 256;
var cronoPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_CRONO_INC}

{%ENDREGION crono}
