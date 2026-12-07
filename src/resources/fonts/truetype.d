module resources.fonts.truetype;

/**
 * Todo - This is unfinished
 */
final class TrueTypeFont {
public:
    void load(string filename) {
        this.bytes = read(filename).as!(ubyte[]);

        this.tableDirectory = readTableDirectory();
        writefln("%s", tableDirectory);

        foreach(i; 0..tableDirectory.numTables) {
            TableRecord tableRecord = readTableRecord();
            tableRecords ~= tableRecord;
            writefln("%s", tableRecord.tag);
        }

        // https://learn.microsoft.com/en-gb/typography/opentype/spec/name
        // if(TableRecord* name = findRecord("name")) {
        //     writefln("name record:");
        //     writefln("%s", *name);

        //     NameTable nameTable = readNameTable(name.offset, name.length);
        //     writefln("name table: %s", nameTable);
        // }

        // https://learn.microsoft.com/en-gb/typography/opentype/spec/head
        if(auto headRecord = findRecord("head")) {
            this.head = readHeadTable(headRecord.offset, headRecord.length);
        }
        // https://learn.microsoft.com/en-gb/typography/opentype/spec/maxp
        if(auto maxpRecord = findRecord("maxp")) {
            this.maxp = readMaxp(maxpRecord.offset, maxpRecord.length);
        }
        // https://learn.microsoft.com/en-gb/typography/opentype/spec/loca
        if(auto locaRecord = findRecord("loca")) {
            this.loca = readLocaTable(locaRecord.offset, locaRecord.length, head.indexToLocFormat);
            assert(loca.numOffsets() == maxp.numGlyphs + 1);
        }
        // https://learn.microsoft.com/en-gb/typography/opentype/spec/hhea
        if(auto hheaRecord = findRecord("hhea")) {
            this.hhea = readHheaTable(hheaRecord.offset);
        }
        // https://learn.microsoft.com/en-gb/typography/opentype/spec/hmtx
        if(auto hmtxRecord = findRecord("hmtx")) {
            this.hmtx = readHmtxTable(hmtxRecord.offset, hmtxRecord.length, hhea.numberOfHMetrics);
        }

        // https://developer.apple.com/fonts/TrueType-Reference-Manual/RM06/Chap6cmap.html
        // https://learn.microsoft.com/en-gb/typography/opentype/spec/cmap
        if(auto cmapRecord = findRecord("cmap")) {
            this.cmap = readCmapTable(cmapRecord.offset, cmapRecord.length);
        }

        // https://learn.microsoft.com/en-gb/typography/opentype/spec/glyf
        if(auto glyfRecord = findRecord("glyf")) {
            readGlyfTable(glyfRecord.offset, glyfRecord.length);
        }











        // https://learn.microsoft.com/en-gb/typography/opentype/spec/post
        if(auto post = findRecord("post")) {
        }
    }
private:
    uint pos;
    ubyte[] bytes;
    TableDirectory tableDirectory;
    TableRecord[] tableRecords;

    Head head;
    Maxp maxp;
    Loca loca;
    Hhea hhea;
    Hmtx hmtx;
    Cmap cmap;

    NameTable readNameTable(uint offset, uint length) {
        pos = offset;
        NameTable nameTable = {
            version_ : readUshort(),
            count    : readUshort(),
            storageOffset   : readUshort()
        };
        if(nameTable.version_!= 0) {
            assert(0, "Todo - Support name table version: ".format(nameTable.version_));
        }
        foreach(i; 0..nameTable.count) {
            nameTable.nameRecords ~= NameRecord(
                platformID : readUshort(),
                encodingID : readUshort(),
                languageID : readUshort(),
                nameID     : readUshort(),
                length     : readUshort(),
                offset     : readUshort()
            );
        }
        uint storageOffset = offset + nameTable.storageOffset;

        // todo - read name storage data for each record @ bytes[storageOffset..storageOffset+length]

        return nameTable;
    }

    Head readHeadTable(uint offset, uint length) {
        pos = offset;
        Head headTable = {
            majorVersion : readUshort(),
            minorVersion : readUshort(),
            fontRevision : Fixed(readUint()),
            checksumAdjustment : readUint(),
            magicNumber : readUint(),
            flags : readUshort(),
            unitsPerEm : readUshort(),
            created : readUlong(),
            modified : readUlong(),
            xMin : readShort(),
            yMin : readShort(),
            xMax : readShort(),
            yMax : readShort(),
            macStyle : readUshort(),
            lowestRecPPEM : readUshort(),
            fontDirectionHint : readShort(),
            indexToLocFormat : readShort(),
            glyphDataFormat : readShort()
        };
        return headTable;
    }

    Maxp readMaxp(uint offset, uint length) {
        pos = offset;
        Maxp maxp = {
            version_ : Fixed(readUint()),
            numGlyphs : readUshort()
        };
        if(maxp.version_.value == 0x00010000) {
            maxp.maxPoints = readUshort();
            maxp.maxContours = readUshort();
            maxp.maxCompositePoints = readUshort();
            maxp.maxCompositeContours = readUshort();
            maxp.maxZones = readUshort();
            maxp.maxTwilightPoints = readUshort();
            maxp.maxStorage = readUshort();
            maxp.maxFunctionDefs = readUshort();
            maxp.maxInstructionDefs = readUshort();
            maxp.maxStackElements = readUshort();
            maxp.maxSizeOfInstructions = readUshort();
            maxp.maxComponentElements = readUshort();
            maxp.maxComponentDepth = readUshort();
        }
        return maxp;
    }

    Cmap readCmapTable(uint offset, uint length) {
        pos = offset;
        Cmap cmapTable = {
            version_ : readUshort(),
            numTables : readUshort()
        };
        foreach(i; 0..cmapTable.numTables) {
            EncodingRecord record = {
                platformID : readUshort(),
                encodingID : readUshort(),
                subtableOffset : readUint()
            };
            cmapTable.encodingRecords ~= record;
        }
        // Find an encoding record that we know how to handle (Unicode)
        foreach(s; cmapTable.encodingRecords) {
            // Unicode BMP (code points 0..65536)
            if((s.platformID == 0 && s.encodingID == 3) ||
                (s.platformID == 3 && s.encodingID == 1))
            {
                CmapSubtable_Format4 subtable = readCmapSubtable(offset + s.subtableOffset);

                // Only one subtable is required, prefer unicode
                break;
            }
        }

        return cmapTable;
    }

    CmapSubtable_Format4 readCmapSubtable(uint offset) {
        pos = offset;
        CmapSubtable_Format4 subtable = {
            format : readUshort(),
            length : readUshort(),
            language : readUshort()
        };
        assert(subtable.format == 4, "Todo - handle format other than 4");
        subtable.segCountX2 = readUshort();
        subtable.searchRange = readUshort();
        subtable.entrySelector = readUshort();
        subtable.rangeShift = readUshort();

        uint segCount = subtable.segCount();
        foreach(i; 0..segCount) {
            subtable.endCode ~= readUshort();
        }
        readUshort(); // reservedPad
        foreach(i; 0..segCount) {
            subtable.startCode ~= readUshort();
        }
        foreach(i; 0..segCount) {
            subtable.idDelta ~= readShort();
        }
        foreach(i; 0..segCount) {
            subtable.idRangeOffset ~= readUshort();
        }
        // The remaining ushorts are the glyphIdArray
        uint glyphIndexArrayLength = (subtable.length - (pos-offset)) / 2;
        foreach(i; 0..glyphIndexArrayLength) {
            subtable.glyphIndexArray ~= readUshort();
        }

        return subtable;
    }

    Loca readLocaTable(uint offset, uint length, ushort indexToLocFormat) {
        pos = offset;
        Loca l = {
            format : indexToLocFormat
        };
        if(indexToLocFormat == 0) {
            uint count = length / 2;
            foreach(i; 0..count) {
                l.offsets16 ~= readUshort();
            }
        } else {
            uint count = length / 4;
            foreach(i; 0..count) {
                l.offsets32 ~= readUint();
            }
        }
        return l;
    }

    Hmtx readHmtxTable(uint offset, uint length, ushort numberOfHMetrics) {
        pos = offset;
        Hmtx h = {};
        foreach(i; 0..numberOfHMetrics) {
            longHorMetric lhm = {
                advanceWidth    : readUshort(),
                leftSideBearing : readShort()
            };
            h.hMetrics ~= lhm;
        }
        return h;
    }

    Hhea readHheaTable(uint offset) {
        pos = offset;
        Hhea h = {
            majorVersion : readUshort(),
            minorVersion : readUshort(),
            ascender : readShort(),
            descender : readShort(),
            lineGap : readShort(),
            advanceWidthMax : readUshort(),
            minLeftSideBearing : readShort(),
            minRightSideBearing : readShort(),
            xMaxExtent : readShort(),
            caretSlopeRise : readShort(),
            caretSlopeRun : readShort(),
            caretOffset : readShort(),
            reserved1 : readShort(),
            reserved2 : readShort(),
            reserved3 : readShort(),
            reserved4 : readShort(),
            metricDataFormat : readShort(),
            numberOfHMetrics : readUshort()
        };
        return h;
    }

    void readGlyfTable(uint offset, uint length) {
        pos = offset;

        GlyfHeader glyfHeader = {
            numberOfContours : readShort(),
            xMin : readShort(),
            yMin : readShort(),
            xMax : readShort(),
            yMax : readShort()
        };

        writefln("glyf = %s", glyfHeader);

        // if numberOfContours >= 0 then this is not a composite glyph
        if(glyfHeader.numberOfContours >= 0) {
            // Read simple glyph data here
            writefln("Simple glyph: contours = %s", glyfHeader.numberOfContours);



        } else {
            // Read composite glyph data here
            writefln("Composite glyph");

        }

    }

    TableDirectory readTableDirectory() {
        TableDirectory t = {
            sfntVersion   : readUint(),
            numTables     : readUshort(),
            searchRange   : readUshort(),
            entrySelector : readUshort(),
            rangeShift    : readUshort()
        };
        return t;
    }
    TableRecord readTableRecord() {
        TableRecord tableRecord = {
            tag       : Tag(readUint()),
            checkSum  : readUint(),
            offset    : readUint(),
            length    : readUint()
        };
        assert((tableRecord.offset & 3) == 0, "TableRecord offset must be 4-byte aligned");
        return tableRecord;
    }
    ubyte readUbyte() {
        ubyte value = bytes[pos];
        pos += 1;
        return value;
    }
    short readShort() {
        short* p = (bytes.ptr + pos).as!(short*);
        short value = byteswap(*p);
        pos += 2;
        return value;
    }
    ushort readUshort() {
        ushort* p = (bytes.ptr + pos).as!(ushort*);
        ushort value = byteswap(*p);
        pos += 2;
        return value;
    }
    uint readUint() {
        uint* p = (bytes.ptr + pos).as!(uint*);
        uint value = bswap(*p);
        pos +=4;
        return value;
    }
    ulong readUlong() {
        ulong* p = (bytes.ptr + pos).as!(ulong*);
        ulong value = bswap(*p);
        pos += 8;
        return value;
    }
    TableRecord* findRecord(string tag) {
        uint value = tag[0].as!uint << 24 | tag[1].as!uint << 16 | tag[2].as!uint << 8 | tag[3].as!uint;
        foreach(ref record; tableRecords) {
            if(record.tag.value == value) {
                return &record;
            }
        }
        return null;
    }
}

//══════════════════════════════════════════════════════════════════════════════════════════════════
private:

import resources.all;
import resources.fonts;
import core.bitop : bswap, byteswap;
import std.file : read;

//------------------------------------------- TableDirectory
struct TableDirectory {
    uint sfntVersion;
    ushort numTables;
    ushort searchRange;
    ushort entrySelector;
    ushort rangeShift;

    string toString() { return "TableDirectory{\n  sfntVersion: 0x%08x\n  numTables: %s\n  searchRange: %s\n  entrySelector: %s\n  rangeShift: %s\n}"
        .format(sfntVersion, numTables, searchRange, entrySelector, rangeShift);
    }
}

//------------------------------------------- TableRecord
struct Tag {
    uint value;
    string toString() {
        return "'%s%s%s%s'".format((value >>> 24).as!char, ((value >>> 16) & 0xFF).as!char, ((value >>> 8) & 0xFF).as!char, (value & 0xFF).as!char);
    }
}
struct TableRecord {
    Tag tag;
    uint checkSum;
    uint offset;
    uint length;
    string toString() {
        return "TableRecord{\n  tag: %s\n  checkSum: 0x%08x\n  offset: %s\n  length: %s\n}"
            .format(tag, checkSum, offset, length);
    }
}

//------------------------------------------- 'name'
struct NameTable {
    ushort version_;
    ushort count;
    ushort storageOffset;
    NameRecord[] nameRecords;
}
struct NameRecord {
    ushort platformID;
    ushort encodingID;
    ushort languageID;
    ushort nameID;
    ushort length;
    ushort offset;
}

//------------------------------------------- 'head'
struct Head {
    ushort majorVersion;
    ushort minorVersion;
    Fixed fontRevision;
    uint checksumAdjustment;
    uint magicNumber;
    ushort flags;
    ushort unitsPerEm;
    ulong created;
    ulong modified;
    short xMin;
    short yMin;
    short xMax;
    short yMax;
    ushort macStyle;
    ushort lowestRecPPEM;
    short fontDirectionHint;
    short indexToLocFormat;
    short glyphDataFormat;

    string toString() {
        return ("HeadTable{\n  majorVersion: %s\n  minorVersion: %s\n  fontRevision: %s\n  "~
                "checksumAdjustment: %s\n  magicNumber: 0x%x\n  flags: 0b%b\n  unitsPerEm: %s\n  "~
                "created: %s\n  modified: %s\n  xMin: %s\n  yMin: %s\n  xMax: %s\n  yMax: %s\n  "~
                "macStyle: 0b%b\n  lowestRecPPEM: %s\n  fontDirectionHint: %s\n  indexToLocFormat: %s\n  "~
                "glyphDataFormat: %s\n }")
            .format(majorVersion, minorVersion, fontRevision, checksumAdjustment, magicNumber,
                    flags, unitsPerEm, created, modified, xMin, yMin, xMax, yMax, macStyle,
                    lowestRecPPEM, fontDirectionHint, indexToLocFormat, glyphDataFormat);
    }
}

//------------------------------------------- 'cmap'
struct Cmap {
    ushort version_;
    ushort numTables;
    EncodingRecord[] encodingRecords;

    string toString() {
        return ("CmapTable{\n  version_: %s\n  numTables: %s\n  encodingRecords: %s\n }")
            .format(version_, numTables, encodingRecords);
    }
}
struct EncodingRecord {
    ushort platformID;
    ushort encodingID;
    uint subtableOffset;

    string toString() {
        return ("EncodingRecord{\n  platformID: %s\n  encodingID: %s\n  subtableOffset: %s\n }")
            .format(platformID, encodingID, subtableOffset);
    }
}
struct CmapSubtable_Format4 {
    ushort format;
    ushort length;
    ushort language;

    ushort segCountX2;
    ushort searchRange;
    ushort entrySelector;
    ushort rangeShift;
    ushort[] endCode;           // length = segCount
    ushort[] startCode;         // length = segCount
    short[] idDelta;            // length = segCount
    ushort[] idRangeOffset;     // length = segCount
    ushort[] glyphIndexArray;   // length = variable

    uint segCount() { return segCountX2 / 2; }

    uint getGlyphIndex(uint codepoint) {
        int segment = findSegment(codepoint);
        if(segment == -1) return 0;

        uint glyph = codepoint;
        ushort theIdRangeOffset = idRangeOffset[segment];

        if(theIdRangeOffset != 0) {
            int glyphIndexOffset = theIdRangeOffset.as!int / 2
                                    + (codepoint.as!int - startCode[segment].as!int)
                                    - (idRangeOffset.length.as!int - segment);

            if(glyphIndexOffset >= 0 && glyphIndexOffset < glyphIndexArray.length.as!int) {
                glyph = glyphIndexArray[glyphIndexOffset];
            }
        }
        if(glyph != 0) {
            glyph = ((glyph.as!int + idDelta[segment]) & 0xffff).as!uint;
        }
        return glyph;
    }
    /** Find the segment index that contains the given character code. Returns -1 if not found. */
    int findSegment(uint ch) {
        foreach(i; 0..segCount()) {
            if(ch >= startCode[i] && ch <= endCode[i]) {
                return i;
            }
        }
        return -1;
    }

    string toString() {
        return ("CmapSubtable{\n  format: %s\n  length: %s\n  language: %s\n  "~
                "segCountX2: %s\n  searchRange: %s\n  entrySelector: %s\n  "~
                "rangeShift: %s\n  endCode: %s\n  startCode: %s\n  idDelta: %s\n  "~
                "idRangeOffset: %s\n  glyphIdArray: %s\n }")
            .format(format, length, language, segCountX2, searchRange, entrySelector,
                    rangeShift, endCode, startCode, idDelta, idRangeOffset, glyphIndexArray);
    }
}
//------------------------------------------- 'maxp'
struct Maxp {
    // version 0.5
    Fixed version_;
    ushort numGlyphs;
    // version 1.0
    ushort maxPoints;
    ushort maxContours;
    ushort maxCompositePoints;
    ushort maxCompositeContours;
    ushort maxZones;
    ushort maxTwilightPoints;
    ushort maxStorage;
    ushort maxFunctionDefs;
    ushort maxInstructionDefs;
    ushort maxStackElements;
    ushort maxSizeOfInstructions;
    ushort maxComponentElements;
    ushort maxComponentDepth;

    string toString() {
        return ("Maxp{\n  version: %s\n  numGlyphs: %s\n  maxPoints: %s\n  maxContours: %s\n  "~
                "maxCompositePoints: %s\n  maxCompositeContours: %s\n  maxZones: %s\n  "~
                "maxTwilightPoints: %s\n  maxStorage: %s\n  maxFunctionDefs: %s\n  "~
                "maxInstructionDefs: %s\n  maxStackElements: %s\n  maxSizeOfInstructions: %s\n  "~
                "maxComponentElements: %s\n  maxComponentDepth: %s\n}")
            .format(version_, numGlyphs, maxPoints, maxContours, maxCompositePoints,
                    maxCompositeContours, maxZones, maxTwilightPoints, maxStorage,
                    maxFunctionDefs, maxInstructionDefs, maxStackElements, maxSizeOfInstructions,
                    maxComponentElements, maxComponentDepth);
    }
}
//------------------------------------------- 'loca'
struct Loca {
    ushort[] offsets16;
    uint[] offsets32;
    ushort format;  // 0 = short offsets (offsets16), 1 = long offsets (offsets32)

    uint numOffsets() {
        return (format == 0 ? offsets16.length : offsets32.length).as!uint;
    }
    uint offset(uint glyph) {
        if(format == 0) {
            assert(glyph < offsets16.length, "Glyph index out of bounds for offsets16");
            return offsets16[glyph].as!uint * 2;
        }
        assert(glyph < offsets32.length, "Glyph index out of bounds for offsets32");
        return offsets32[glyph];
    }
    uint numGlyphs(uint glyph) {
        if(glyph >= numOffsets() - 1) return 0;
        uint mul = format == 0 ? 2 : 1;
        return (offset(glyph + 1) - offset(glyph)) * mul;
    }
}
//------------------------------------------- 'hhea'
struct Hhea {
    ushort majorVersion;
    ushort minorVersion;
    short ascender;
    short descender;
    short lineGap;
    ushort advanceWidthMax;
    short minLeftSideBearing;
    short minRightSideBearing;
    short xMaxExtent;
    short caretSlopeRise;
    short caretSlopeRun;
    short caretOffset;
    short reserved1;
    short reserved2;
    short reserved3;
    short reserved4;
    short metricDataFormat;
    ushort numberOfHMetrics;
}

//------------------------------------------- 'hmtx'
struct Hmtx {
    longHorMetric[] hMetrics;
    short[] leftSideBearings;
}
//------------------------------------------- 'glyf'
struct GlyfHeader {
    short numberOfContours;
    short xMin;
    short yMin;
    short xMax;
    short yMax;
}
struct SimpleGlyfTable {
    ushort[] endPtsOfContours;
    ushort[] instructionLength;
    ubyte[] instructions;
    ubyte[] flags;
    // Followed by the actual coordinates (x and y) for the points in the glyph
}

//-------------------------------------------
alias FWORD = short;
alias UFWORD = ushort;

struct longHorMetric {
    ushort advanceWidth;
    short leftSideBearing;
}
struct Fixed {
    uint value;

    float toFloat() { return value / 65536.0f; }
    short integerPart() {
        return (value >>> 16).as!short;
    }
    ushort fractionalPart() {
        return (value & 0xFFFF).as!ushort;
    }
    string toString() {
        return "%s.%s".format(integerPart(), fractionalPart());
    }
}
