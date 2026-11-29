
{%REGION drunkenlogo}

//======================================================================
//
//	drunkenlogo, 256x256@8, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 65536 = 66048
//
//	Time-stamp: 2026-11-29, 16:38:20
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_DRUNKENLOGO_INC}
{$DEFINE GRIT_DRUNKENLOGO_INC}

const drunkenlogoBitmapLen = 65536;
      drunkenlogoBitmapMax = 16384;
var drunkenlogoBitmap: array [0..16383] of LongWord; cvar; external;

const drunkenlogoPalLen = 512;
      drunkenlogoPalMax = 256;
var drunkenlogoPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_DRUNKENLOGO_INC}

{%ENDREGION drunkenlogo}
