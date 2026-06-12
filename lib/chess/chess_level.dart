import 'chess_piece.dart';

class InitialPiece {
  final int row;
  final int col;
  final ChessPieceType type;
  final ChessColor color;

  const InitialPiece(this.row, this.col, this.type, this.color);
}

class ChessLevel {
  final int id;
  final String title;
  final String description;
  final List<InitialPiece> pieces;

  const ChessLevel({
    required this.id,
    required this.title,
    required this.description,
    required this.pieces,
  });

  // Factory constructor to initialize a level from a FEN string
  factory ChessLevel.fromFen({
    required int id,
    required String title,
    required String description,
    required String fen,
  }) {
    return ChessLevel(
      id: id,
      title: title,
      description: description,
      pieces: parseFen(fen),
    );
  }
}

// Parses standard Chinese Chess FEN string to a list of InitialPiece coordinates
List<InitialPiece> parseFen(String fen) {
  final parts = fen.trim().split(' ');
  final boardStr = parts[0];
  final ranks = boardStr.split('/');
  final List<InitialPiece> pieces = [];

  for (int r = 0; r < ranks.length && r < 10; r++) {
    final rank = ranks[r];
    int c = 0;
    for (int i = 0; i < rank.length && c < 9; i++) {
      final char = rank[i];
      final code = char.codeUnitAt(0);
      if (code >= 48 && code <= 57) { // '0' to '9'
        c += code - 48;
      } else {
        final color = char == char.toUpperCase() ? ChessColor.red : ChessColor.black;
        final typeChar = char.toLowerCase();
        ChessPieceType? type;
        switch (typeChar) {
          case 'r':
            type = ChessPieceType.rook;
            break;
          case 'n':
          case 'h':
            type = ChessPieceType.knight;
            break;
          case 'b':
          case 'e':
            type = ChessPieceType.bishop;
            break;
          case 'a':
            type = ChessPieceType.advisor;
            break;
          case 'k':
          case 'g':
            type = ChessPieceType.king;
            break;
          case 'c':
            type = ChessPieceType.cannon;
            break;
          case 'p':
            type = ChessPieceType.pawn;
            break;
        }
        if (type != null) {
          pieces.add(InitialPiece(r, c, type, color));
        }
        c++;
      }
    }
  }
  return pieces;
}

// Preset classic endgame levels
final List<ChessLevel> chessEndgameLevels = [
  ChessLevel(
    id: 1,
    title: '单兵夺势 (Single Pawn)',
    description: '红方仅剩一兵一帅，黑方有一士一将。利用帅的牵制和兵的步步进逼，将死或困毙黑将！',
    pieces: [
      // Red pieces (Bottom)
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(3, 4, ChessPieceType.pawn, ChessColor.red), // Advanced Pawn
      
      // Black pieces (Top)
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(1, 4, ChessPieceType.advisor, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 2,
    title: '单车控制 (Single Rook)',
    description: '红方单车对战黑方双士。车是威力最大的棋子，利用底线穿插和照面规则击破防线！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(5, 4, ChessPieceType.rook, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(0, 5, ChessPieceType.advisor, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 3,
    title: '双马饮泉 (Double Knights)',
    description: '红方双马长驱直入，黑方有双士一象。通过双马连环、八角马或卧槽马的配合完成绝杀！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(7, 3, ChessPieceType.knight, ChessColor.red),
      InitialPiece(6, 5, ChessPieceType.knight, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(0, 5, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(2, 2, ChessPieceType.bishop, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 4,
    title: '兵临城下 (Cannon & Pawn)',
    description: '红方一炮一兵围城，黑方双士固守。以兵为炮架，或以将为炮架，打出绝杀的一击！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(6, 4, ChessPieceType.cannon, ChessColor.red),
      InitialPiece(2, 4, ChessPieceType.pawn, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(1, 4, ChessPieceType.advisor, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 5,
    title: '马兵合击 (Knight & Pawn)',
    description: '红方一马一兵，黑方一将一双士一象。马走日控场，兵作先锋，精妙配合方可破局。',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(4, 3, ChessPieceType.knight, ChessColor.red),
      InitialPiece(3, 4, ChessPieceType.pawn, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(1, 4, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(2, 4, ChessPieceType.bishop, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 6,
    title: '千里独行 (Single Rook March)',
    description: '红方单车对阵黑方双士双象。红车需巧妙穿插切断防线，利用将照面支持，破除黑方双士双象防守！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(1, 0, ChessPieceType.rook, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(1, 4, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(2, 2, ChessPieceType.bishop, ChessColor.black),
      InitialPiece(2, 6, ChessPieceType.bishop, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 7,
    title: '七星聚会 (Seven Stars Gathering)',
    description: '象棋残局之王“七星聚会”的经典演练。红方车兵与黑方车卒对峙，局势千变万化，攻防生死仅在一线之间！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(9, 0, ChessPieceType.rook, ChessColor.red),
      InitialPiece(3, 3, ChessPieceType.pawn, ChessColor.red),
      InitialPiece(3, 4, ChessPieceType.pawn, ChessColor.red),
      InitialPiece(3, 5, ChessPieceType.pawn, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 8, ChessPieceType.rook, ChessColor.black),
      InitialPiece(6, 3, ChessPieceType.pawn, ChessColor.black),
      InitialPiece(6, 4, ChessPieceType.pawn, ChessColor.black),
      InitialPiece(6, 5, ChessPieceType.pawn, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 8,
    title: '三英战吕布 (Three Heroes)',
    description: '红方双车一马（三英）包围黑方单车双士（吕布）。如何有效协同兵力击溃黑车的强力袭扰是获胜关键！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(9, 1, ChessPieceType.rook, ChessColor.red),
      InitialPiece(9, 7, ChessPieceType.rook, ChessColor.red),
      InitialPiece(7, 4, ChessPieceType.knight, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 1, ChessPieceType.rook, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(0, 5, ChessPieceType.advisor, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 9,
    title: '蚯蚓降龙 (Earthworm & Dragon)',
    description: '经典排局“蚯蚓降龙”。红方双兵（蚯蚓）凭借精妙的卡位与照面，牵制并降伏黑方双车（巨龙）！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(4, 4, ChessPieceType.pawn, ChessColor.red),
      InitialPiece(3, 4, ChessPieceType.pawn, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 0, ChessPieceType.rook, ChessColor.black),
      InitialPiece(0, 8, ChessPieceType.rook, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 10,
    title: '野马操田 (Wild Horse in Field)',
    description: '经典排局“野马操田”。红方单车马三兵对阵黑方车双士双象。看红马如何在开阔地带奔袭制胜！',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(9, 1, ChessPieceType.rook, ChessColor.red),
      InitialPiece(7, 2, ChessPieceType.knight, ChessColor.red),
      InitialPiece(3, 2, ChessPieceType.pawn, ChessColor.red),
      InitialPiece(3, 4, ChessPieceType.pawn, ChessColor.red),
      InitialPiece(3, 6, ChessPieceType.pawn, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(0, 7, ChessPieceType.rook, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(0, 5, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(2, 2, ChessPieceType.bishop, ChessColor.black),
      InitialPiece(2, 6, ChessPieceType.bishop, ChessColor.black),
    ],
  ),
  ChessLevel(
    id: 11,
    title: '炮马争雄 (Cannon & Knight)',
    description: '红方炮马合击，黑方单马双士顽守。炮马配合攻势凌厉，考查残局中经典子力的协同进攻技术。',
    pieces: [
      // Red pieces
      InitialPiece(9, 4, ChessPieceType.king, ChessColor.red),
      InitialPiece(7, 4, ChessPieceType.cannon, ChessColor.red),
      InitialPiece(6, 3, ChessPieceType.knight, ChessColor.red),

      // Black pieces
      InitialPiece(0, 4, ChessPieceType.king, ChessColor.black),
      InitialPiece(1, 4, ChessPieceType.knight, ChessColor.black),
      InitialPiece(0, 3, ChessPieceType.advisor, ChessColor.black),
      InitialPiece(0, 5, ChessPieceType.advisor, ChessColor.black),
    ],
  ),
  ChessLevel.fromFen(
    id: 12,
    title: '气吞关右 (Gas Swallowing Guanyu)',
    description: '《适情雅趣》第一局。红方虽处危局，但通过弃子夺先、车炮马精妙协同完成绝杀！',
    fen: '2baka3/3P3N1/bN7/7nc/9/4C1P2/P5n1P/B3R3B/4Apr2/2RAK3c',
  ),
  ChessLevel.fromFen(
    id: 13,
    title: '马蹀阏氏 (Horse Trampling Yanzhi)',
    description: '《适情雅趣》第二局。双方子力繁杂，红方需合理运用双马与车炮形成侧翼夹击。',
    fen: 'C3kab2/4a4/n3c1n2/3Np1p2/1R4P2/1R7/4P4/4B4/1pCp1p3/1crAK1N2',
  ),
  ChessLevel.fromFen(
    id: 14,
    title: '羝羊触藩 (Ram Butts Fence)',
    description: '《适情雅趣》第三局。局势紧绷，兵临九宫，红方以退为进，巧妙化解危机并展开反击。',
    fen: '1rbckaP2/3PaP1r1/1P2b4/1R7/Nn7/CRBp1n3/4C4/9/4p1p2/1c3K3',
  ),
  ChessLevel.fromFen(
    id: 15,
    title: '良将安边 (Good General Pacifies Border)',
    description: '《适情雅趣》第四局。以车马炮的配合为特色，利用马后炮和闷杀技巧摧毁防线！',
    fen: '2bk1ab2/4a4/9/p1P6/3NC4/4Pp3/P5n2/4B3N/4Ar3/1RBAK2cr',
  ),
  ChessLevel.fromFen(
    id: 16,
    title: '淮阴遇汉 (Huaiyin Meets Han)',
    description: '《适情雅趣》第五局。难度极高，需要精细计算马的落点与车炮的借力打法。',
    fen: '2ba1k3/4a1R2/9/1cp2N3/1Nb6/3n2P2/4C4/3AB4/3r1p1n1/2R1KAr1c',
  ),
  ChessLevel.fromFen(
    id: 17,
    title: '蝇垂骥尾 (Fly on Horse Tail)',
    description: '《适情雅趣》第六局。红方兵力单薄，但车马炮攻防有度，紧咬黑方防线破局。',
    fen: '2b1kabn1/4aR3/3R2N2/4p1p2/5P3/4P4/3N2Pr1/4C1n2/3pAr3/4K3c',
  ),
  ChessLevel.fromFen(
    id: 18,
    title: '春雷惊蛰 (Spring Thunder Awakens)',
    description: '《适情雅趣》第七局。如春雷乍惊，以迅雷不及掩耳之势发动多子协力的连续将军。',
    fen: '3a2b2/1P1k5/2Pab4/7RC/9/9/2P2c3/2NA5/3KAr3/cnn1r4',
  ),
  ChessLevel.fromFen(
    id: 19,
    title: '珠藏韫柜 (Pearl Hidden in Cabinet)',
    description: '《适情雅趣》第八局。棋子隐秘配合，红方双马一炮在极狭窄空间中辗转腾挪。',
    fen: 'C1bac1RN1/r2Rak3/7n1/1rP6/2N1P1p2/9/9/2n6/5p3/4Kc3',
  ),
  ChessLevel.fromFen(
    id: 20,
    title: '神龟出洛 (Divine Tortoise Emerges)',
    description: '《适情雅趣》第九局。攻防重心瞬息万变，红方利用双车与炮帅联手奠定胜局。',
    fen: '3a1k3/1C7/c4a3/8N/3P5/9/8C/B8/r2pnpp2/4K1cRR',
  ),
  ChessLevel.fromFen(
    id: 21,
    title: '鸳鸯戏水 (Mandarin Ducks Playing)',
    description: '《适情雅趣》第十局。以双车双马等对称子力展开战术围剿，犹如鸳鸯在水面穿行。',
    fen: '4kab1C/4a4/9/1R7/4P1N2/2N3B2/1n5r1/4n4/4A4/c1BAK4',
  ),
  ChessLevel.fromFen(
    id: 22,
    title: '群鼠争穴 (Mice Fighting for Hole)',
    description: '《适情雅趣》第十一局。九宫内黑棋杂乱拥挤，红方巧妙利用其中缝隙完成致命一击！',
    fen: '3k2b2/4P4/crR1b2Rc/9/9/9/9/1C3N1C1/4p1r2/2p2K3',
  ),
  ChessLevel.fromFen(
    id: 23,
    title: '颠猿饮涧 (Tumbling Monkey Drinking)',
    description: '《适情雅趣》第十二局。双车与双马在敌阵中如灵猿般翻飞穿插，快速破除防守。',
    fen: '1C2kab2/rN2a2R1/2r1c3b/9/9/5R3/9/7C1/9/3K5',
  ),
  ChessLevel.fromFen(
    id: 24,
    title: '目视横流 (Eyes Watching Overflow)',
    description: '《适情雅趣》第十三局。残局局面开阔，对行棋精准度要求极高，红先胜。',
    fen: '4k4/3P2P2/b2N2R2/7r1/2b6/9/9/3n5/4p3r/2R2K3',
  ),
  ChessLevel.fromFen(
    id: 25,
    title: '独鹿鸣泽 (Single Deer Crying)',
    description: '《适情雅趣》第十四局。双士双象健全，红方以车炮和单马的绝妙杀势进行破防。',
    fen: 'C3k4/4a1r2/5a3/1N7/1Cp6/1R7/9/3p5/4p3r/3K5',
  ),
  ChessLevel.fromFen(
    id: 26,
    title: '妙振兵铃 (Wonderful Soldier Bell)',
    description: '《适情雅趣》第十五局。红方底线兵险恶，如何运用马炮与双兵震慑黑将是核心！',
    fen: 'r1b1k4/c1PPaRc2/r2ab3n/4C4/7RC/9/9/9/4p4/3K5',
  ),
];
