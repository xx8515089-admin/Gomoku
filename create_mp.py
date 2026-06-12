import os

base_dir = r"d:\works\flutter\workspace\Gomoku\miniprogram"
pages_dir = os.path.join(base_dir, "pages")
lobby_dir = os.path.join(pages_dir, "lobby")
game_dir = os.path.join(pages_dir, "game")

os.makedirs(lobby_dir, exist_ok=True)
os.makedirs(game_dir, exist_ok=True)

files = {}

files["project.config.json"] = """{
  "description": "Gomoku Mini Program",
  "packOptions": {
    "ignore": [],
    "include": []
  },
  "setting": {
    "urlCheck": false,
    "es6": true,
    "postcss": true,
    "minified": true
  },
  "compileType": "miniprogram",
  "libVersion": "3.3.4",
  "appid": "",
  "projectname": "gomoku-mp",
  "simulatorType": "wechat",
  "simulatorPluginLibVersion": {},
  "condition": {}
}"""

files["app.json"] = """{
  "pages": [
    "pages/lobby/lobby",
    "pages/game/game"
  ],
  "window": {
    "backgroundTextStyle": "light",
    "navigationBarBackgroundColor": "#2C3E50",
    "navigationBarTitleText": "五子棋联机版",
    "navigationBarTextStyle": "white"
  },
  "style": "v2",
  "sitemapLocation": "sitemap.json"
}"""

files["app.js"] = """App({
  globalData: {
    socket: null,
    roomId: null,
    myPlayer: null,
    serverUrl: 'ws://127.0.0.1:8080'
  }
})"""

files["app.wxss"] = """page {
  background-color: #ECF0F1;
  font-family: -apple-system, BlinkMacSystemFont, 'Helvetica Neue', Helvetica, Segoe UI, Arial, Roboto, 'PingFang SC', 'miui', 'Hiragino Sans GB', 'Microsoft Yahei', sans-serif;
}
"""

files["pages/lobby/lobby.json"] = """{
  "navigationBarTitleText": "大厅"
}"""

files["pages/lobby/lobby.wxml"] = """<view class="container">
  <view class="title">五子棋 联机版</view>
  
  <view class="form-group">
    <view class="label">服务器地址:</view>
    <input class="input" value="{{serverUrl}}" bindinput="onUrlInput" />
  </view>

  <button class="btn primary" bindtap="createRoom">创建房间</button>

  <view class="divider">
    <view class="line"></view>
    <view class="text">或</view>
    <view class="line"></view>
  </view>

  <view class="form-group">
    <view class="label">房间号:</view>
    <input class="input" type="number" value="{{roomId}}" bindinput="onRoomInput" placeholder="输入房间号" />
  </view>

  <button class="btn secondary" bindtap="joinRoom">加入房间</button>

  <view class="status">{{statusMessage}}</view>
</view>"""

files["pages/lobby/lobby.wxss"] = """.container {
  padding: 40rpx;
  display: flex;
  flex-direction: column;
  align-items: center;
}
.title {
  font-size: 48rpx;
  font-weight: bold;
  color: #2C3E50;
  margin-top: 60rpx;
  margin-bottom: 80rpx;
}
.form-group {
  width: 100%;
  margin-bottom: 40rpx;
}
.label {
  font-size: 28rpx;
  color: #666;
  margin-bottom: 10rpx;
}
.input {
  width: 100%;
  height: 80rpx;
  border: 2rpx solid #ccc;
  border-radius: 8rpx;
  padding: 0 20rpx;
  box-sizing: border-box;
  background: white;
}
.btn {
  width: 100%;
  height: 88rpx;
  line-height: 88rpx;
  border-radius: 8rpx;
  font-size: 32rpx;
  font-weight: bold;
}
.primary {
  background-color: #2C3E50;
  color: white;
}
.secondary {
  background-color: #E6B35A;
  color: #333;
}
.divider {
  display: flex;
  align-items: center;
  width: 100%;
  margin: 40rpx 0;
}
.line {
  flex: 1;
  height: 2rpx;
  background-color: #ddd;
}
.text {
  padding: 0 20rpx;
  color: #999;
  font-size: 28rpx;
}
.status {
  margin-top: 40rpx;
  color: #E74C3C;
  font-size: 28rpx;
}
"""

files["pages/lobby/lobby.js"] = """const app = getApp()

Page({
  data: {
    serverUrl: 'ws://127.0.0.1:8080',
    roomId: '',
    statusMessage: ''
  },

  onUrlInput(e) {
    this.setData({ serverUrl: e.detail.value })
  },

  onRoomInput(e) {
    this.setData({ roomId: e.detail.value })
  },

  connectSocket(onOpenCallback) {
    this.setData({ statusMessage: '连接中...' });
    if (app.globalData.socket) {
      app.globalData.socket.close();
    }
    
    app.globalData.serverUrl = this.data.serverUrl;
    const socket = wx.connectSocket({
      url: this.data.serverUrl,
      success: () => {
        console.log('Socket connect trigger');
      },
      fail: (err) => {
        this.setData({ statusMessage: '连接失败: ' + err.errMsg });
      }
    });

    socket.onOpen(() => {
      this.setData({ statusMessage: '连接成功，发送请求...' });
      app.globalData.socket = socket;
      onOpenCallback(socket);
    });

    socket.onError((err) => {
      this.setData({ statusMessage: 'WebSocket错误' });
    });

    // Listen to messages for room setup
    socket.onMessage((res) => {
      try {
        const data = JSON.parse(res.data);
        if (data.type === 'room_created') {
          app.globalData.roomId = data.roomId;
          app.globalData.myPlayer = data.player; // 1
          wx.navigateTo({ url: '/pages/game/game' });
          this.setData({ statusMessage: '' });
        } else if (data.type === 'joined') {
          app.globalData.roomId = this.data.roomId;
          app.globalData.myPlayer = data.player; // 2
          wx.navigateTo({ url: '/pages/game/game' });
          this.setData({ statusMessage: '' });
        } else if (data.type === 'error') {
          this.setData({ statusMessage: data.message });
        }
      } catch (e) {
        console.error(e);
      }
    });
  },

  createRoom() {
    this.connectSocket((socket) => {
      socket.send({ data: JSON.stringify({ type: 'create_room' }) });
    });
  },

  joinRoom() {
    if (!this.data.roomId) {
      this.setData({ statusMessage: '请输入房间号' });
      return;
    }
    this.connectSocket((socket) => {
      socket.send({ 
        data: JSON.stringify({ 
          type: 'join_room', 
          roomId: this.data.roomId 
        }) 
      });
    });
  }
})
"""

files["pages/game/game.json"] = """{
  "navigationBarTitleText": "五子棋对战",
  "disableScroll": true
}"""

files["pages/game/game.wxml"] = """<view class="container">
  <view class="header">
    <view class="room-info">房间号: {{roomId}}</view>
    <view class="player-info">
      <view>你是: {{myPlayer === 1 ? '黑子' : '白子'}}</view>
      <view class="turn-status {{currentPlayer === myPlayer ? 'my-turn' : ''}}">{{turnText}}</view>
    </view>
  </view>

  <view class="board-wrapper">
    <canvas type="2d" id="boardCanvas" class="board" bindtap="onBoardTap"></canvas>
  </view>
</view>"""

files["pages/game/game.wxss"] = """.container {
  display: flex;
  flex-direction: column;
  align-items: center;
  height: 100vh;
}
.header {
  width: 100%;
  padding: 30rpx 40rpx;
  background: white;
  box-shadow: 0 4rpx 8rpx rgba(0,0,0,0.05);
  display: flex;
  justify-content: space-between;
  align-items: center;
  box-sizing: border-box;
}
.room-info {
  font-size: 32rpx;
  font-weight: bold;
}
.player-info {
  text-align: right;
  font-size: 28rpx;
}
.turn-status {
  margin-top: 8rpx;
  color: #666;
  font-weight: bold;
}
.my-turn {
  color: #27ae60;
}
.board-wrapper {
  margin-top: 60rpx;
  width: 90vw;
  height: 90vw;
  max-width: 450px;
  max-height: 450px;
  background-color: #E6B35A;
  border-radius: 16rpx;
  box-shadow: 0 10rpx 20rpx rgba(0,0,0,0.2);
  padding: 4vw;
  box-sizing: border-box;
}
.board {
  width: 100%;
  height: 100%;
}
"""

files["pages/game/game.js"] = """const app = getApp()

Page({
  data: {
    roomId: '',
    myPlayer: 1,
    currentPlayer: 1,
    turnText: '等待对手加入...',
    opponentJoined: false,
    gameActive: true
  },

  boardSize: 15,
  board: [],
  canvas: null,
  ctx: null,
  cellSize: 0,
  padding: 0,

  onLoad() {
    this.setData({
      roomId: app.globalData.roomId,
      myPlayer: app.globalData.myPlayer,
      opponentJoined: app.globalData.myPlayer === 2 // If I am player 2, opponent is already there
    });
    
    this.updateTurnText();

    // Init empty board
    for (let i = 0; i < this.boardSize; i++) {
      this.board.push(new Array(this.boardSize).fill(0));
    }

    this.initCanvas();
    this.setupSocket();
  },

  onUnload() {
    if (app.globalData.socket) {
      app.globalData.socket.close();
      app.globalData.socket = null;
    }
  },

  updateTurnText() {
    if (!this.data.opponentJoined) {
      this.setData({ turnText: '等待对手加入...' });
    } else {
      if (this.data.currentPlayer === this.data.myPlayer) {
        this.setData({ turnText: '你的回合' });
      } else {
        this.setData({ turnText: '对手回合...' });
      }
    }
  },

  setupSocket() {
    const socket = app.globalData.socket;
    if (!socket) return;

    socket.onMessage((res) => {
      try {
        const data = JSON.parse(res.data);
        if (data.type === 'opponent_joined') {
          wx.showToast({ title: '对手已加入', icon: 'success' });
          this.setData({ opponentJoined: true });
          this.updateTurnText();
        } else if (data.type === 'make_move') {
          this.handleOpponentMove(data.row, data.col);
        } else if (data.type === 'restart_game') {
          wx.showToast({ title: '对手重新开始了游戏', icon: 'none' });
          this.resetGame();
        } else if (data.type === 'opponent_left') {
          wx.showModal({
            title: '提示',
            content: '对手已断开连接',
            showCancel: false,
            success: () => {
              wx.navigateBack();
            }
          });
        }
      } catch (e) {
        console.error(e);
      }
    });
  },

  initCanvas() {
    const query = wx.createSelectorQuery()
    query.select('#boardCanvas')
      .fields({ node: true, size: true })
      .exec((res) => {
        const canvas = res[0].node
        const ctx = canvas.getContext('2d')

        const dpr = wx.getSystemInfoSync().pixelRatio
        canvas.width = res[0].width * dpr
        canvas.height = res[0].height * dpr
        ctx.scale(dpr, dpr)

        this.canvas = canvas
        this.ctx = ctx
        
        // CSS dimensions for interaction
        this.cssWidth = res[0].width;
        this.cssHeight = res[0].height;

        this.cellSize = this.cssWidth / this.boardSize;
        this.padding = this.cellSize / 2;

        this.drawBoard();
      })
  },

  drawBoard() {
    if (!this.ctx) return;
    const ctx = this.ctx;
    const w = this.cssWidth;
    const h = this.cssHeight;

    ctx.clearRect(0, 0, w, h);

    ctx.strokeStyle = 'rgba(52, 73, 94, 0.6)';
    ctx.lineWidth = 1;

    // Draw lines
    for (let i = 0; i < this.boardSize; i++) {
      ctx.beginPath();
      ctx.moveTo(this.padding, this.padding + i * this.cellSize);
      ctx.lineTo(w - this.padding, this.padding + i * this.cellSize);
      ctx.stroke();

      ctx.beginPath();
      ctx.moveTo(this.padding + i * this.cellSize, this.padding);
      ctx.lineTo(this.padding + i * this.cellSize, h - this.padding);
      ctx.stroke();
    }

    // Draw dots
    const dots = [[3, 3], [11, 3], [3, 11], [11, 11], [7, 7]];
    ctx.fillStyle = 'rgba(52, 73, 94, 0.8)';
    dots.forEach(d => {
      ctx.beginPath();
      ctx.arc(this.padding + d[0] * this.cellSize, this.padding + d[1] * this.cellSize, 3, 0, 2 * Math.PI);
      ctx.fill();
    });

    // Draw pieces
    for (let i = 0; i < this.boardSize; i++) {
      for (let j = 0; j < this.boardSize; j++) {
        if (this.board[i][j] !== 0) {
          this.drawPiece(i, j, this.board[i][j]);
        }
      }
    }
  },

  drawPiece(row, col, player) {
    const ctx = this.ctx;
    const x = this.padding + col * this.cellSize;
    const y = this.padding + row * this.cellSize;
    const radius = this.cellSize / 2 - 2;

    ctx.beginPath();
    ctx.arc(x, y, radius, 0, 2 * Math.PI);

    const gradient = ctx.createRadialGradient(x - radius/3, y - radius/3, radius/5, x, y, radius);
    if (player === 1) { // Black
      gradient.addColorStop(0, '#555');
      gradient.addColorStop(1, '#000');
    } else { // White
      gradient.addColorStop(0, '#fff');
      gradient.addColorStop(1, '#ccc');
    }

    ctx.fillStyle = gradient;
    ctx.shadowColor = 'rgba(0, 0, 0, 0.4)';
    ctx.shadowBlur = 4;
    ctx.shadowOffsetX = 2;
    ctx.shadowOffsetY = 2;
    ctx.fill();

    // reset shadow
    ctx.shadowColor = 'transparent';
    ctx.shadowBlur = 0;
    ctx.shadowOffsetX = 0;
    ctx.shadowOffsetY = 0;
  },

  onBoardTap(e) {
    if (!this.data.gameActive || !this.data.opponentJoined) return;
    if (this.data.currentPlayer !== this.data.myPlayer) return;

    // touch coordinates relative to canvas
    const x = e.detail.x;
    const y = e.detail.y;

    const col = Math.round((x - this.padding) / this.cellSize);
    const row = Math.round((y - this.padding) / this.cellSize);

    if (row >= 0 && row < this.boardSize && col >= 0 && col < this.boardSize && this.board[row][col] === 0) {
      this.makeMove(row, col);
      
      // Send to server
      const socket = app.globalData.socket;
      if (socket) {
        socket.send({
          data: JSON.stringify({
            type: 'make_move',
            roomId: this.data.roomId,
            row: row,
            col: col
          })
        });
      }
    }
  },

  handleOpponentMove(row, col) {
    this.makeMove(row, col);
  },

  makeMove(row, col) {
    this.board[row][col] = this.data.currentPlayer;
    this.drawBoard();

    if (this.checkWin(row, col, this.data.currentPlayer)) {
      this.setData({ gameActive: false });
      wx.showModal({
        title: this.data.currentPlayer === this.data.myPlayer ? '你赢了！🎉' : '你输了...😢',
        content: '是否再来一局？',
        success: (res) => {
          if (res.confirm) {
            this.requestRestart();
          } else {
            wx.navigateBack();
          }
        }
      });
    } else {
      this.setData({
        currentPlayer: this.data.currentPlayer === 1 ? 2 : 1
      });
      this.updateTurnText();
    }
  },

  requestRestart() {
    const socket = app.globalData.socket;
    if (socket) {
      socket.send({
        data: JSON.stringify({
          type: 'restart_game',
          roomId: this.data.roomId
        })
      });
    }
    this.resetGame();
  },

  resetGame() {
    for (let i = 0; i < this.boardSize; i++) {
      this.board[i].fill(0);
    }
    this.setData({
      currentPlayer: 1,
      gameActive: true
    });
    this.updateTurnText();
    this.drawBoard();
  },

  checkWin(row, col, player) {
    const dirs = [
      [[0, 1], [0, -1]],
      [[1, 0], [-1, 0]],
      [[1, 1], [-1, -1]],
      [[1, -1], [-1, 1]]
    ];

    for (let dir of dirs) {
      let count = 1;
      for (let d of dir) {
        let r = row + d[0];
        let c = col + d[1];
        while (r >= 0 && r < this.boardSize && c >= 0 && c < this.boardSize && this.board[r][c] === player) {
          count++;
          r += d[0];
          c += d[1];
        }
      }
      if (count >= 5) return true;
    }
    return false;
  }
})
"""

for filepath, content in files.items():
    full_path = os.path.join(base_dir, filepath)
    with open(full_path, "w", encoding="utf-8") as f:
        f.write(content)

print("All miniprogram files created successfully!")
