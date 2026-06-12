const app = getApp()

Page({
  data: {
    roomId: '',
    myPlayer: 1,
    currentPlayer: 1,
    turnText: '等待对手加入...',
    opponentJoined: false,
    gameActive: true,
    myTotalTimeText: '15:00',
    opponentTotalTimeText: '15:00'
  },

  TOTAL_TIME: 15 * 60,
  STEP_TIME: 60,
  timerId: null,
  myTotalTime: 0,
  opponentTotalTime: 0,
  stepTime: 0,

  boardSize: 15,
  board: [],
  moveHistory: [],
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
    this.myTotalTime = this.TOTAL_TIME;
    this.opponentTotalTime = this.TOTAL_TIME;
    this.stepTime = this.STEP_TIME;
    
    this.updateTimeDisplay();

    if (this.data.opponentJoined) {
      this.startTimer();
    }

    // Init empty board
    for (let i = 0; i < this.boardSize; i++) {
      this.board.push(new Array(this.boardSize).fill(0));
    }

    this.initCanvas();
    this.setupSocket();
  },

  onUnload() {
    if (this.timerId) clearInterval(this.timerId);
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
        this.setData({ turnText: `你的回合 (${this.stepTime}s)` });
      } else {
        this.setData({ turnText: `对手回合... (${this.stepTime}s)` });
      }
    }
  },

  formatTime(seconds) {
    const m = Math.floor(seconds / 60).toString().padStart(2, '0');
    const s = (seconds % 60).toString().padStart(2, '0');
    return `${m}:${s}`;
  },

  updateTimeDisplay() {
    const { currentPlayer, myPlayer, opponentJoined, moveHistory } = this.data;
    const canUndo = opponentJoined && currentPlayer !== myPlayer && moveHistory.length > 0;

    this.setData({
      myTotalTimeText: this.formatTime(this.myTotalTime),
      opponentTotalTimeText: this.formatTime(this.opponentTotalTime),
      canUndo: canUndo
    });
    this.updateTurnText();
  },

  startTimer() {
    if (this.timerId) clearInterval(this.timerId);
    this.timerId = setInterval(() => {
      if (!this.data.gameActive || !this.data.opponentJoined) {
        clearInterval(this.timerId);
        return;
      }

      this.stepTime--;
      if (this.data.currentPlayer === this.data.myPlayer) {
        this.myTotalTime--;
      } else {
        this.opponentTotalTime--;
      }

      this.updateTimeDisplay();

      if (this.stepTime <= 0 || (this.data.currentPlayer === this.data.myPlayer && this.myTotalTime <= 0)) {
        clearInterval(this.timerId);
        if (this.data.currentPlayer === this.data.myPlayer) {
          const socket = app.globalData.socket;
          if (socket) {
            socket.send({ data: JSON.stringify({ type: 'resign', roomId: this.data.roomId }) });
          }
          this.setData({ gameActive: false });
          wx.showModal({
            title: '提示',
            content: '你已超时，自动认输',
            showCancel: false,
            success: () => {
              wx.navigateBack();
            }
          });
        }
      } else if (this.data.currentPlayer !== this.data.myPlayer && this.opponentTotalTime <= 0) {
        clearInterval(this.timerId);
      }
    }, 1000);
  },

  setupSocket() {
    let socket = app.globalData.socket;
    if (!socket) return;

    let reconnectAttempts = 0;
    const maxReconnects = 15;

    const attachSocketListeners = (s) => {
      s.onMessage((res) => {
        try {
          const data = JSON.parse(res.data);
          if (data.type === 'opponent_joined') {
            wx.showToast({ title: '对手已加入', icon: 'success' });
            this.setData({ opponentJoined: true });
            this.startTimer();
            this.updateTimeDisplay();
          } else if (data.type === 'opponent_disconnected') {
            wx.showToast({ title: '对手掉线，等待重连', icon: 'none' });
            this.setData({ opponentJoined: false, turnText: '对手掉线...' });
            if (this.timerId) clearInterval(this.timerId);
          } else if (data.type === 'reconnected') {
            wx.showToast({ title: '重连成功', icon: 'success' });
            this.setData({ opponentJoined: true });
            this.startTimer();
            this.updateTimeDisplay();
          } else if (data.type === 'make_move') {
            this.handleOpponentMove(data.row, data.col);
          } else if (data.type === 'restart_game') {
            wx.showToast({ title: '对手重新开始了游戏', icon: 'none' });
            this.resetGame();
          } else if (data.type === 'opponent_left') {
            wx.showModal({
              title: '提示',
              content: '对手已退出或重连超时',
              showCancel: false,
              success: () => {
                wx.navigateBack();
              }
            });
          } else if (data.type === 'undo_request') {
            wx.showModal({
              title: '提示',
              content: '对手请求悔棋，是否同意？',
              success: (modalRes) => {
                if (modalRes.confirm) {
                  s.send({ data: JSON.stringify({ type: 'undo_response', roomId: this.data.roomId, agreed: true }) });
                  this.executeUndo();
                } else {
                  s.send({ data: JSON.stringify({ type: 'undo_response', roomId: this.data.roomId, agreed: false }) });
                }
              }
            });
          } else if (data.type === 'undo_response') {
            if (data.agreed) {
              wx.showToast({ title: '对手同意了悔棋', icon: 'success' });
              this.executeUndo();
            } else {
              wx.showToast({ title: '对手拒绝了悔棋', icon: 'none' });
            }
          } else if (data.type === 'resign') {
            if (this.timerId) clearInterval(this.timerId);
            wx.showModal({
              title: '你赢了！🎉',
              content: '对手已认输，是否再来一局？',
              success: (modalRes) => {
                this.setData({ gameActive: false });
                if (modalRes.confirm) {
                  this.requestRestart();
                } else {
                  wx.navigateBack();
                }
              }
            });
          }
        } catch (e) {
          console.error(e);
        }
      });

      s.onClose(() => {
        if (!this.data.gameActive) return;
        
        if (reconnectAttempts < maxReconnects) {
          reconnectAttempts++;
          wx.showToast({ title: `断线重连中 (${reconnectAttempts})...`, icon: 'loading' });
          setTimeout(() => {
            const newSocket = wx.connectSocket({
              url: app.globalData.serverUrl,
              success: () => {}
            });
            
            newSocket.onOpen(() => {
              app.globalData.socket = newSocket;
              attachSocketListeners(newSocket);
              newSocket.send({ 
                data: JSON.stringify({ 
                  type: 'reconnect', 
                  roomId: this.data.roomId, 
                  player: this.data.myPlayer 
                }) 
              });
              reconnectAttempts = 0;
            });
          }, 2000);
        } else {
          wx.showModal({
            title: '提示',
            content: '连接已断开且重连失败',
            showCancel: false,
            success: () => wx.navigateBack()
          });
        }
      });
    };

    attachSocketListeners(socket);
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
    const x = e.changedTouches[0].x;
    const y = e.changedTouches[0].y;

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
    this.moveHistory.push({row, col});
    this.drawBoard();

    if (this.checkWin(row, col, this.data.currentPlayer)) {
      if (this.timerId) clearInterval(this.timerId);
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
      this.stepTime = this.STEP_TIME;
      this.setData({
        currentPlayer: this.data.currentPlayer === 1 ? 2 : 1
      });
      this.startTimer();
      this.updateTimeDisplay();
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
    this.moveHistory = [];
    this.myTotalTime = this.TOTAL_TIME;
    this.opponentTotalTime = this.TOTAL_TIME;
    this.stepTime = this.STEP_TIME;
    this.setData({
      currentPlayer: 1,
      gameActive: true
    });
    this.updateTimeDisplay();
    this.startTimer();
    this.drawBoard();
  },

  executeUndo() {
    if (this.moveHistory.length > 0) {
      const lastMove = this.moveHistory.pop();
      this.board[lastMove.row][lastMove.col] = 0;
      this.stepTime = this.STEP_TIME;
      this.setData({
        currentPlayer: this.data.currentPlayer === 1 ? 2 : 1,
        gameActive: true
      });
      this.startTimer();
      this.updateTimeDisplay();
      this.drawBoard();
    }
  },

  requestUndo() {
    if (!this.data.gameActive || !this.data.opponentJoined || this.moveHistory.length === 0) return;
    const socket = app.globalData.socket;
    if (socket) {
      socket.send({ data: JSON.stringify({ type: 'undo_request', roomId: this.data.roomId }) });
      wx.showToast({ title: '已请求悔棋，等待同意', icon: 'none' });
    }
  },

  requestResign() {
    if (!this.data.gameActive || !this.data.opponentJoined) return;
    wx.showModal({
      title: '提示',
      content: '确定要认输吗？',
      success: (res) => {
        if (res.confirm) {
          const socket = app.globalData.socket;
          if (socket) {
            socket.send({ data: JSON.stringify({ type: 'resign', roomId: this.data.roomId }) });
          }
          this.setData({ gameActive: false });
          wx.showToast({ title: '你认输了', icon: 'none' });
        }
      }
    });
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
