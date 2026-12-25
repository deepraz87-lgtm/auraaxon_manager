// Gapless 24kHz PCM16 Web Audio API player for Aura Director Live Voice
(function () {
  let audioCtx = null;
  let nextPlayTime = 0;
  let activeSources = [];

  function ensureContext(sampleRate) {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return null;
    if (!audioCtx || audioCtx.state === 'closed') {
      audioCtx = new AudioCtx({ sampleRate: sampleRate || 24000 });
      nextPlayTime = audioCtx.currentTime;
    }
    if (audioCtx.state === 'suspended') {
      audioCtx.resume().catch(function () {});
    }
    return audioCtx;
  }

  function base64ToInt16(base64) {
    const binary = window.atob(base64);
    const len = binary.length;
    const bytes = new Uint8Array(len);
    for (let i = 0; i < len; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return new Int16Array(bytes.buffer, bytes.byteOffset, Math.floor(bytes.byteLength / 2));
  }

  window.auraLiveAudio = {
    init: function (sampleRate) {
      ensureContext(sampleRate || 24000);
    },
    enqueueBase64Pcm: function (base64Pcm, sampleRate) {
      try {
        const rate = sampleRate || 24000;
        const ctx = ensureContext(rate);
        if (!ctx) return;

        const pcm16 = base64ToInt16(base64Pcm);
        if (!pcm16 || pcm16.length === 0) return;

        const float32 = new Float32Array(pcm16.length);
        for (let i = 0; i < pcm16.length; i++) {
          float32[i] = pcm16[i] / 32768.0;
        }

        const buffer = ctx.createBuffer(1, float32.length, rate);
        buffer.getChannelData(0).set(float32);

        const source = ctx.createBufferSource();
        source.buffer = buffer;
        source.connect(ctx.destination);

        const now = ctx.currentTime;
        if (nextPlayTime < now + 0.02) {
          nextPlayTime = now + 0.02;
        }
        source.start(nextPlayTime);
        nextPlayTime += buffer.duration;

        activeSources.push(source);
        source.onended = function () {
          const idx = activeSources.indexOf(source);
          if (idx !== -1) activeSources.splice(idx, 1);
        };
      } catch (e) {
        console.warn('auraLiveAudio enqueue error:', e);
      }
    },
    stop: function () {
      for (let i = 0; i < activeSources.length; i++) {
        try {
          activeSources[i].stop();
        } catch (_) {}
      }
      activeSources = [];
      if (audioCtx) {
        nextPlayTime = audioCtx.currentTime;
      }
    },
    isPlaying: function () {
      if (!audioCtx) return false;
      return activeSources.length > 0 && nextPlayTime > audioCtx.currentTime;
    },
    dispose: function () {
      this.stop();
      if (audioCtx && audioCtx.state !== 'closed') {
        audioCtx.close().catch(function () {});
      }
      audioCtx = null;
      nextPlayTime = 0;
    },
  };
})();
