import 'chess_piece.dart';

class BlindChessTurnState {
  const BlindChessTurnState({this.playerOneColor, this.activePlayer = 1})
    : assert(activePlayer == 1 || activePlayer == 2);

  final ChessColor? playerOneColor;
  final int activePlayer;

  bool get colorsAssigned => playerOneColor != null;

  ChessColor? get activeColor => colorForPlayer(activePlayer);

  int get nextPlayer => activePlayer == 1 ? 2 : 1;

  ChessColor? colorForPlayer(int player) {
    final firstColor = playerOneColor;
    if (firstColor == null) {
      return null;
    }
    return player == 1 ? firstColor : opposite(firstColor);
  }

  BlindChessTurnState assignFromFlip(ChessColor flippedColor) {
    if (colorsAssigned) {
      return this;
    }
    return BlindChessTurnState(
      playerOneColor: activePlayer == 1 ? flippedColor : opposite(flippedColor),
      activePlayer: activePlayer,
    );
  }

  BlindChessTurnState advance() {
    return BlindChessTurnState(
      playerOneColor: playerOneColor,
      activePlayer: nextPlayer,
    );
  }

  Map<String, dynamic> toWire() {
    return {
      'playerOneColor': playerOneColor?.index,
      'activePlayer': activePlayer,
    };
  }

  factory BlindChessTurnState.fromWire(Object? value) {
    if (value is! Map) {
      return const BlindChessTurnState();
    }
    final color = _colorFromWire(value['playerOneColor']);
    final activePlayer = value['activePlayer'] == 2 ? 2 : 1;
    return BlindChessTurnState(
      playerOneColor: color,
      activePlayer: activePlayer,
    );
  }

  static ChessColor opposite(ChessColor color) {
    return color == ChessColor.red ? ChessColor.black : ChessColor.red;
  }

  static ChessColor? _colorFromWire(Object? value) {
    if (value is! int || value < 0 || value >= ChessColor.values.length) {
      return null;
    }
    return ChessColor.values[value];
  }
}
