/**
 * WeatherParticleLayer.ets - 天气粒子动画层（Canvas + requestAnimationFrame）
 *
 * 【效果】根据天气类型渲染动态粒子：
 * - halo: 晴/热   → 太阳光晕（径向渐变 + 呼吸动画）
 * - rain: 雨/雷雨 → 斜落雨滴
 * - snow: 雪      → 飘落雪花（正弦横向摆动）
 * - fog:  雾/霾   → 缓慢漂移的淡雾粒子
 * - none: 阴/多云 → 不渲染，保留原有动图/渐变背景
 *
 * 【性能与生命周期】
 * - onVisibleAreaChange 控制启停：页面不可见即停止渲染（省电）
 * - @Watch 监听天气变化，切换时自动重建粒子
 * - hitTestBehavior: None，不拦截任何触摸事件（分享按钮等可正常点击）
 *
 * 【帧驱动】@ohos.animator 的 Animator 无限循环（跟随屏幕刷新率，约60fps），
 * onFrame 回调里重绘 Canvas —— 替代 requestAnimationFrame（本 SDK 无全局 rAF）。
 *
 * 【用法】
 * WeatherParticleLayer({ weatherIcon: this.weather.weather_icon })
 *   .width('100%').height('100%')
 */

import animator, { AnimatorOptions, AnimatorResult } from '@ohos.animator';
import { WeatherUtils } from '../utils/WeatherUtils';

// 雨滴粒子
interface RainDrop {
  x: number;
  y: number;
  speed: number; // 每帧下落像素
  len: number;   // 雨丝长度
}

// 雪花粒子
interface SnowFlake {
  x: number;
  y: number;
  speed: number;  // 每帧下落像素
  r: number;      // 半径
  sway: number;   // 水平摆动幅度
  phase: number;  // 摆动相位
}

// 雾粒子
interface FogPuff {
  x: number;
  y: number;
  speed: number; // 每帧右移像素
  r: number;
  alpha: number; // 透明度
}

@Component
export struct WeatherParticleLayer {
  @Prop @Watch('onIconChange') weatherIcon: string = '';

  private ctx: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private animator: AnimatorResult | null = null;
  private frame: number = 0;
  private w: number = 0;
  private h: number = 0;
  private particleType: string = 'none';
  private inited: boolean = false;
  private rains: RainDrop[] = [];
  private snows: SnowFlake[] = [];
  private fogs: FogPuff[] = [];

  aboutToAppear(): void {
    this.particleType = WeatherUtils.getParticleType(this.weatherIcon);
  }

  aboutToDisappear(): void {
    this.stopLoop();
  }

  // 天气切换：重建粒子（只切换类型变化时重建，避免无谓开销）
  private onIconChange(): void {
    const t: string = WeatherUtils.getParticleType(this.weatherIcon);
    if (t !== this.particleType) {
      this.particleType = t;
      this.inited = false;
    }
  }

  private startLoop(): void {
    if (this.animator !== null) {
      return;
    }
    this.frame = 0;
    const opts: AnimatorOptions = {
      duration: 1000,
      easing: 'linear',
      delay: 0,
      fill: 'forwards',
      direction: 'normal',
      iterations: -1, // 无限循环
      begin: 0,
      end: 1
    };
    const anim: AnimatorResult = this.getUIContext().createAnimator(opts);
    anim.onFrame = () => {
      this.onFrame();
    };
    anim.play();
    this.animator = anim;
  }

  private stopLoop(): void {
    if (this.animator !== null) {
      this.animator.cancel();
      this.animator = null;
    }
  }

  // 每帧回调（跟随屏幕刷新率，约 60fps）
  private onFrame(): void {
    if (this.w <= 0 || this.h <= 0) {
      return;
    }
    this.ensureParticles();
    this.draw();
    this.frame++;
  }

  // 按粒子类型初始化粒子数组（类型切换时重建）
  private ensureParticles(): void {
    if (this.inited) {
      return;
    }
    this.inited = true;
    this.rains = [];
    this.snows = [];
    this.fogs = [];
    if (this.particleType === 'rain') {
      for (let i = 0; i < 30; i++) {
        const d: RainDrop = {
          x: Math.random() * (this.w + 80) - 20,
          y: Math.random() * this.h,
          speed: 7 + Math.random() * 5,
          len: 12 + Math.random() * 10
        };
        this.rains.push(d);
      }
    } else if (this.particleType === 'snow') {
      for (let i = 0; i < 40; i++) {
        const s: SnowFlake = {
          x: Math.random() * this.w,
          y: Math.random() * this.h,
          speed: 0.5 + Math.random() * 1.2,
          r: 1.5 + Math.random() * 2,
          sway: 0.4 + Math.random() * 0.8,
          phase: Math.random() * Math.PI * 2
        };
        this.snows.push(s);
      }
    } else if (this.particleType === 'fog') {
      for (let i = 0; i < 14; i++) {
        const f: FogPuff = {
          x: Math.random() * this.w,
          y: Math.random() * this.h,
          speed: 0.3 + Math.random() * 0.6,
          r: 40 + Math.random() * 60,
          alpha: 0.03 + Math.random() * 0.04
        };
        this.fogs.push(f);
      }
    }
  }

  private draw(): void {
    const ctx: CanvasRenderingContext2D = this.ctx;
    ctx.clearRect(0, 0, this.w, this.h);
    if (this.particleType === 'halo') {
      this.drawHalo(ctx);
    } else if (this.particleType === 'rain') {
      this.drawRain(ctx);
    } else if (this.particleType === 'snow') {
      this.drawSnow(ctx);
    } else if (this.particleType === 'fog') {
      this.drawFog(ctx);
    }
  }

  // 太阳光晕：径向渐变双层 + 正弦呼吸
  private drawHalo(ctx: CanvasRenderingContext2D): void {
    const sx: number = this.w * 0.82;
    const sy: number = this.h * 0.2;
    const breathe: number = Math.sin(this.frame * 0.04) * 0.15 + 1.0;
    const baseR: number = Math.min(this.w, this.h) * 0.28 * breathe;
    // 外层光晕
    const grad = ctx.createRadialGradient(sx, sy, 0, sx, sy, baseR * 2.5);
    grad.addColorStop(0, 'rgba(255, 224, 130, 0.45)');
    grad.addColorStop(0.4, 'rgba(255, 208, 100, 0.12)');
    grad.addColorStop(1, 'rgba(255, 208, 100, 0)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(sx, sy, baseR * 2.5, 0, Math.PI * 2);
    ctx.fill();
    // 核心亮球
    const core = ctx.createRadialGradient(sx, sy, 0, sx, sy, baseR);
    core.addColorStop(0, 'rgba(255, 244, 200, 0.9)');
    core.addColorStop(0.6, 'rgba(255, 224, 130, 0.35)');
    core.addColorStop(1, 'rgba(255, 224, 130, 0)');
    ctx.fillStyle = core;
    ctx.beginPath();
    ctx.arc(sx, sy, baseR, 0, Math.PI * 2);
    ctx.fill();
  }

  // 雨滴：斜向雨丝，出界后从顶部重新生成
  private drawRain(ctx: CanvasRenderingContext2D): void {
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.4)';
    ctx.lineWidth = 1.4;
    ctx.lineCap = 'round';
    for (let i = 0; i < this.rains.length; i++) {
      const d: RainDrop = this.rains[i];
      d.y += d.speed;
      d.x -= d.speed * 0.3;
      if (d.y > this.h + 20 || d.x < -30) {
        d.y = -20 - Math.random() * 40;
        d.x = Math.random() * (this.w + 80) - 20;
      }
      ctx.beginPath();
      ctx.moveTo(d.x, d.y);
      ctx.lineTo(d.x + d.len * 0.35, d.y - d.len);
      ctx.stroke();
    }
  }

  // 雪花：缓慢下落 + 正弦摆动，出界后重置
  private drawSnow(ctx: CanvasRenderingContext2D): void {
    ctx.fillStyle = 'rgba(255, 255, 255, 0.9)';
    for (let i = 0; i < this.snows.length; i++) {
      const s: SnowFlake = this.snows[i];
      s.y += s.speed;
      s.x += Math.sin(this.frame * 0.05 + s.phase) * s.sway;
      if (s.y > this.h + 10) {
        s.y = -10;
        s.x = Math.random() * this.w;
      }
      if (s.x < -5) {
        s.x = this.w + 5;
      } else if (s.x > this.w + 5) {
        s.x = -5;
      }
      ctx.beginPath();
      ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  // 雾：大而淡的颗粒缓慢右移
  private drawFog(ctx: CanvasRenderingContext2D): void {
    for (let i = 0; i < this.fogs.length; i++) {
      const f: FogPuff = this.fogs[i];
      f.x += f.speed;
      if (f.x - f.r > this.w) {
        f.x = -f.r;
      }
      ctx.fillStyle = 'rgba(225, 230, 238, ' + f.alpha + ')';
      ctx.beginPath();
      ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onReady(() => {
        this.startLoop();
      })
      .onAreaChange((oldArea: Area, newArea: Area) => {
        this.w = Number(newArea.width);
        this.h = Number(newArea.height);
      })
      .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean) => {
        if (isVisible) {
          this.startLoop();
        } else {
          this.stopLoop();
        }
      })
      .hitTestBehavior(HitTestMode.None)
  }
}
