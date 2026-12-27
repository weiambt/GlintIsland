// One deterministic, low-resolution painting. No idle animation loop.
(() => {
  const canvas = document.querySelector('#land');
  const ctx = canvas.getContext('2d');
  const w = canvas.width, h = canvas.height, water = 179;
  let seed = 402;
  const rand = () => (seed = seed * 16807 % 2147483647) / 2147483647;
  function rect(color, x, y, width=1, height=1) {
    ctx.fillStyle = color;
    ctx.fillRect(Math.floor(x), Math.floor(y), Math.ceil(width), Math.ceil(height));
  }
  const sky = ctx.createLinearGradient(0, 0, 0, water);
  ['#131d43','#233675','#395ea3','#45b2bc','#a2ecd1','#ffdcad'].forEach((c,i)=>sky.addColorStop(i/5,c));
  rect(sky,0,0,w,h);
  // Northern lights
  for (let x=0;x<w;x++) {
    const v = 75 + 27*Math.sin(x*0.019) + 8*Math.cos(x*0.04) + 5*Math.sin(x*0.09);
    const glow = ctx.createLinearGradient(0,v-73,0,v+10);
    glow.addColorStop(0,'#60ffcb00');
    glow.addColorStop(.75,'#63ffd3aa');
    glow.addColorStop(.9,'#84ffd884');
    glow.addColorStop(1,'#a9fdfa00');
    ctx.globalAlpha = .38 + .2*Math.cos(x*.08) + .25*rand();
    rect(glow,x,v-74,1,86);
  }
  ctx.globalAlpha = 1;
  for(let i=0;i<550;i++) {
    const x=rand()*w, y=rand()*118;
    rect(rand()>.5?'#fff9':'#eef6ff55',x,y);
    if (i%31===0) {
      rect('#fff9',x-1,y,3); rect('#fff9',x,y-1,1,3);
    }
  }
  const halo=ctx.createRadialGradient(525,61,8,525,61,49);
  halo.addColorStop(0,'#fffacd77');
  halo.addColorStop(1,'#fffacd00');
  rect(halo,470,7,110,110);
  for(let y=-14;y<=14;y++) {
    const r=Math.round(Math.sqrt(210-y*y));
    rect('#fff4ca',525-r,61+y,2*r);
  }
  for(let i=0;i<54;i++) {
    const x=rand()*w, y=rand()*54+70;
    const length=rand()*68;
    rect('#c2ffef35',x,y,length);
    rect('#e2ffee3d',x+7,y-2,length*.6,2);
  }
  function pine(x,y,size,color) {
    rect(color,x,y-size,1,size+1);
    for(let k=2;k<size;k++) {
      const r=Math.floor((.11+.07*rand())*k*(.57+(k%5)/7));
      rect(color,x-r,y-size+k,2*r+1);
    }
  }
  // Ridgelines, lit faces and the tree line on both banks.
  for (let layer=0;layer<4;layer++) {
    let jitter=0;
    for (let x=0;x<w;x++) {
      const edge=Math.abs(x-316)/320;
      jitter=.86*jitter+(rand()-.5)*3;
      const peak=10*Math.sin(.051*x+layer*7)+6*Math.cos(.11*x+layer)+3*Math.sin(.18*x);
      const y=Math.min(water-1, Math.round(144+layer*12-edge*(44-layer*4)+peak*(1-layer*.13)+jitter));
      const base=['#497fb1','#335787','#1a4265','#0e2a46'][layer];
      rect(base,x,y,1,water-y);
      if(layer<2) {
        const snow=Math.max(0, (106+layer*13-y)*.5+rand()*6);
        if(snow>3) rect(layer?'#547da2':'#96d6e5',x,y,1,snow);
      } else if(rand()>.3) pine(x,y,rand()*8+3,base);
    }
  }
  for(let y=water;y<h;y++) {
    const distance=y-water;
    const shift=Math.floor(rand()*6-3);
    ctx.drawImage(canvas,0,water-1-distance,640,1,shift,y,w,1);
    rect('#13346477',0,y,w);
    for(let i=0;i<28;i++) {
      rect(rand()>.6?'#93f8ee48':'#14264942',rand()*w,y,rand()*17);
    }
    if(rand()>.3) rect('#ffdec581',520+rand()*19-10,y,3+rand()*18);
  }
  for(const side of [0,1]) {
    for(let x=0;x<260;x++) {
      const col=side?w-x-1:x;
      const y=Math.floor(174 + x*.35 + 8*Math.sin(x*.044+side*4));
      rect('#09182b',col,y,1,h-y);
      if(rand()>.64) pine(col,y,Math.max(4,(.2+rand())*(1-x/260)*90),'#09182b');
    }
  }
  for(let i=0;i<90;i++) {
    const x=rand()*w;
    if(x<126 || x>502) rect('#e6ff94bb',x,rand()*58+185,rand()+.25);
  }
})();
