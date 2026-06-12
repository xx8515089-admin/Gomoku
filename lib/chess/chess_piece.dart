enum ChessColor { red, black }

enum ChessPieceType {
  king,    // 帥 / 將
  advisor, // 仕 / 士
  bishop,  // 相 / 象
  knight,  // 傌 / 馬
  rook,    // 俥 / 車
  cannon,  // 炮 / 砲
  pawn,    // 兵 / 卒
}

class ChessPiece {
  final String? _id;
  String get id => _id ?? '${color.name}_${type.name}_${identityHashCode(this)}';
  final ChessPieceType type;
  final ChessColor color;

  const ChessPiece({
    String? id,
    required this.type,
    required this.color,
  }) : _id = id;

  String get displayName {
    switch (type) {
      case ChessPieceType.king:
        return color == ChessColor.red ? '帥' : '將';
      case ChessPieceType.advisor:
        return color == ChessColor.red ? '仕' : '士';
      case ChessPieceType.bishop:
        return color == ChessColor.red ? '相' : '象';
      case ChessPieceType.knight:
        return color == ChessColor.red ? '傌' : '馬';
      case ChessPieceType.rook:
        return color == ChessColor.red ? '俥' : '車';
      case ChessPieceType.cannon:
        return color == ChessColor.red ? '炮' : '砲';
      case ChessPieceType.pawn:
        return color == ChessColor.red ? '兵' : '卒';
    }
  }

  // Create a copy of the piece
  ChessPiece copy() {
    return ChessPiece(id: id, type: type, color: color);
  }

  @override
  String toString() => '${color == ChessColor.red ? "Red" : "Black"} $displayName';
}

class ChessPosition {
  final int row; // 0 to 9
  final int col; // 0 to 8

  const ChessPosition(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChessPosition &&
          runtimeType == other.runtimeType &&
          row == other.row &&
          col == other.col;

  @override
  int get hashCode => row.hashCode ^ col.hashCode;

  @override
  String toString() => '($row, $col)';
}

class ChessMove {
  final ChessPosition from;
  final ChessPosition to;
  final ChessPiece piece;
  final ChessPiece? capturedPiece;

  const ChessMove({
    required this.from,
    required this.to,
    required this.piece,
    this.capturedPiece,
  });

  @override
  String toString() => '$piece: $from -> $to${capturedPiece != null ? " (captured $capturedPiece)" : ""}';
}
