const app = getApp()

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
