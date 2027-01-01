//+------------------------------------------------------------------+
//|                                                      PATools.mq5  |
//|        RTH 当日K线计数 + EMA + 缺口 + 按钮交易面板 (v1.00)         |
//+------------------------------------------------------------------+
// 说明: 原 TradingView 指标是"指标", 但 MQL5 指标线程禁止调用 OrderSend
//       (编译期报错 "function is not allowed in indicator"), 因此带交易
//       的版本必须以 EA 实现 —— 图表观感与指标一致 (K线计数 / EMA / 缺口),
//       加载位置为"专家顾问"。
//+------------------------------------------------------------------+
#property copyright "PATools"
#property version   "1.94"
#property description "RTH 当日K线计数 (每 X 根标注) + EMA + 上涨/下跌缺口"
#property description "v1.94: BUY STOP 的点差补偿改为动态 — 取下单时的实时点差 (InpStopSpreadCompTicks 作为额外加码)"
#property description "v1.93: STOP 支持点差补偿与点差上限过滤"
#property description "v1.92: LOCK/UNLOCK 按钮再加宽 10% (96→106px)"
#property description "v1.91: LOCK/UNLOCK 按钮加宽到 96px, 修复 UNLOCK 首字母被裁切"
#property description "v1.90: 三个下单按钮统一用 STP 配色; 底部新增 LOCK/UNLOCK 控制止损线是否跟随最新收盘K线 (默认 UNLOCK)"
#property description "v1.81: 三个下单按钮统一色系 (以 STP 为基准), 左→右 LMT/MKT/STP 由浅入深"
#property description "v1.80: 新增 LMT 按钮 (左于 MARKET) — 按当前价挂限价单消除滑点; 有挂单时止损线停止自动跟随"
#property description "v1.70: 止盈改为 2R/3R 各一半; 浮盈达 1R 自动推平保 (底部 AUTO 按钮可关闭, 状态记忆)"
#property description "v1.60: 止损线中部新增 ▲/▼ 微调按钮 (每次移动上一根K线振幅)"
#property description "v1.52: RESET 改为对准正在进行的那根K线的低/高价 (空仓自动跟随仍用已收线K线)"
#property description "v1.51: 默认两段止盈改为 1R 平一半 / 2R 平一半"
#property description "v1.50: 底部新增 RTH/ETH 按钮 — 切换 EMA 显示 RTH 版 (仅常规时段推进, 默认) 或标准全时段版"
#property description "v1.41: 修复两段止盈手数不等分 (0.1/0.2) — 改为先把手数取到偶数个 step 再对半切, 保证两段严格等量"
#property description "v1.40: 底部按钮左侧显示纽约时间 HH:MM:SS, 右侧显示当前K线收盘倒计时 MM:SS"
#property description "v1.31: 默认两段止盈改为 1R / 3R"
#property description "v1.30: 底部居中新增 CANCEL (撤全部挂单) / RESET (止损线重置到最新收盘K线低/高价, 有持仓也生效)"
#property description "v1.20: 按钮与止损线水平对齐; MARKET/STOP 靠右, RISK/HALF/ALL/EVEN 靠左并各自配色; 计数字号缩小; 空仓时止损线自动跟随最新收盘K线的低/高价"
#property description "v1.10: K线计数与 EMA 仅统计 RTH 常规时段 (默认纽约 09:30-16:00), 自动处理美国夏令时/冬令时"
#property description "止损线 (可拖动) + MARKET/STOP/HALF/ALL/EVEN + 风险比例 0.5/1/2/3/5%"
#property description "止盈两段: 2R 平一半, 3R 平一半; 浮盈达 1R 自动推平保 (AUTO 按钮可关)"

//------------------------------ 输入参数 ------------------------------//
input group "=== Style ==="
input color  InpTextColor   = clrBlack;   // 计数字体颜色
input int    InpShowEvery   = 2;          // 每隔多少根K线标注一次
input double InpPadFactor   = 0.6;        // 数字与最低价距离 (× ATR14)
input double InpUIScale     = 1.0;        // 按钮缩放 (0.6~1.5)

input group "=== RTH 常规交易时段 ==="
input bool   InpRthOnly      = true;      // 仅统计/计算 RTH 时段 (关闭=全天)
input string InpRthStart     = "09:30";   // RTH 开始 (纽约时间 HH:MM)
input string InpRthEnd       = "16:00";   // RTH 结束 (纽约时间 HH:MM)
input string InpServerGMTOff = "auto";    // 服务器时区: auto 或小时数 (如 2 / 3 / -5)

input group "=== Trend ==="
input bool   InpShowEma     = true;       // 显示 EMA
input int    InpEmaLen      = 20;         // EMA 周期
input bool   InpColorByTrend= false;      // 数字按趋势着色 (EMA上方绿/下方红)
input color  InpEmaUpColor  = clrTeal;    // EMA 上行颜色
input color  InpEmaDnColor  = clrMaroon;  // EMA 下行颜色

input group "=== Gap ==="
input bool   InpShowGap     = true;       // 显示缺口
input color  InpBullGapColor= C'76,175,80';   // 上涨缺口颜色
input color  InpBearGapColor= C'255,82,82';   // 下跌缺口颜色
input int    InpGapOpacity  = 88;         // 缺口透明度 (0-100, 越大越淡)
input int    InpLookbackBars= 1000;       // 历史回放根数 (启动时重建缺口)

input group "=== Trade ==="
input color  InpSLColor     = C'244,67,54';    // 止损线颜色
input double InpRiskDefault = 0.5;             // 启动风险比例 (%)
input double InpTP1_R       = 2.0;             // 第一段止盈 (倍 R)
input double InpTP2_R       = 3.0;             // 第二段止盈 (倍 R)
input int    InpLotDecimals = 2;               // 手数截断小数位
input int    InpLimitOffsetTicks = 0;          // 限价单挂单偏移 (tick, 0=买用Bid/卖用Ask)
input int    InpStopSpreadCompTicks = 0;       // BUY STOP 在实时点差之外额外上移的 tick 数 (0=只按实时点差)
input int    InpMaxSpreadTicks      = 0;       // 点差超过该 tick 数时拒绝挂 STOP (0=不检查)
input long   InpMagic       = 20261228;        // 魔术号
input string InpOrderComment= "PATools";       // 订单注释

//------------------------------ 常量/全局 ------------------------------//
#define DIR_FLAT  0
#define DIR_UP    1
#define DIR_DOWN -1

string   g_prefix   = "PA_";
double   g_uiScale  = 1.0;

double   g_slPrice      = 0.0;    // 止损线价格
bool     g_autoBE       = true;   // 自动推平保开关 (AUTO 按钮)
bool     g_slLocked     = false;  // 止损线跟随锁定 (LOCK 按钮): true=停止跟随
int      g_side         = DIR_FLAT; // 当前方向 (由止损线与现价关系判定)
double   g_riskPercent  = 0.5;    // 当前风险比例 (%)
double   g_riskValues[5] = {0.5, 1.0, 2.0, 3.0, 5.0};

datetime g_lastBarTime  = 0;      // 上次处理的已收线K线时间
bool     g_histReady    = false;

// RTH 会话参数
int      g_rthStartMin     = 570;   // 09:30 (纽约时间, 分钟)
int      g_rthEndMin       = 960;   // 16:00
int      g_serverGmtSec    = 0;     // 服务器时间相对 GMT 的偏移 (秒)
datetime g_lastOffsetCalc  = 0;     // 上次重算偏移的时间

// 缺口记录 (box 的 MQL5 等价物)
struct GapRec
  {
   string   name;      // 矩形对象名
   bool     isUp;      // true=上涨缺口, false=下跌缺口
   double   top;       // 上沿价格
   double   bot;       // 下沿价格
   datetime leftT;     // 左边界时间 (摆动点时间)
   datetime topT;      // 上沿最后变化时间
   datetime botT;      // 下沿最后变化时间
   int      phase;     // 0=扩张阶段, 1=收缩阶段
  };
GapRec  g_gaps[];
int     g_gapSeq = 0;

// 前置声明 (CloseAll/CloseHalf 中会调用到后面定义的 UI 函数)
void LayoutUI();
void UpdateUI();
void CreateInfoLabels();
void UpdateClockLabels();

//------------------------------ 小工具 ------------------------------//
int UI(int px)   { return (int)MathRound(px * g_uiScale); }
int Font(int px) { return (int)MathMax(6, (int)MathRound(px * g_uiScale)); }

string SLName()     { return g_prefix + "SL"; }
string RiskName()   { return g_prefix + "RISK"; }
string HalfName()   { return g_prefix + "HALF"; }
string AllName()    { return g_prefix + "ALL"; }
string EvenName()   { return g_prefix + "EVEN"; }
string MarketName() { return g_prefix + "MARKET"; }
string StopName()   { return g_prefix + "STOP"; }
string CancelName() { return g_prefix + "CANCEL"; }
string ResetName()  { return g_prefix + "RESET"; }
string NytName()    { return g_prefix + "NYT"; }     // 纽约时间 (底部左侧)
string CdownName()  { return g_prefix + "CDOWN"; }   // K线收盘倒计时 (底部右侧)
string EmaBtnName() { return g_prefix + "EMAMODE"; } // EMA 模式切换 (RTH / ETH)
string UpName()     { return g_prefix + "SLUP"; }    // 止损线上移一格
string DownName()   { return g_prefix + "SLDN"; }    // 止损线下移一格
string AutoName()   { return g_prefix + "AUTOBE"; }  // 自动推平保开关
string LimitName()  { return g_prefix + "LIMIT"; }   // 限价单 (回踩) 按钮
string LockName()   { return g_prefix + "SLLOCK"; }  // 止损线跟随锁定

// 颜色按透明度混入背景色 (MT5 OBJ_RECTANGLE 不支持 alpha, 用混色模拟)
//   MQL5 的 color 内部为 0x00BBGGRR, 分量需按位取出
color BlendColor(color c, color bg, int transparency)
  {
   double a = (100.0 - (double)transparency) / 100.0;   // 实色占比
   if(a < 0.0) a = 0.0;
   if(a > 1.0) a = 1.0;

   uint cv  = (uint)c;
   uint bgv = (uint)bg;
   int r0 = (int)(cv  & 0xFF),       g0 = (int)((cv  >> 8) & 0xFF),  b0 = (int)((cv  >> 16) & 0xFF);
   int r1 = (int)(bgv & 0xFF),       g1 = (int)((bgv >> 8) & 0xFF),  b1 = (int)((bgv >> 16) & 0xFF);

   int r = (int)MathRound(r0 * a + r1 * (1.0 - a));
   int g = (int)MathRound(g0 * a + g1 * (1.0 - a));
   int b = (int)MathRound(b0 * a + b1 * (1.0 - a));
   return (color)(r | (g << 8) | (b << 16));
  }

color ChartBg()
  {
   return (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
  }

//------------------------------ RTH 时段 ------------------------------//
// 美国夏令时规则 (自 2007 起):
//   开始 = 3 月第 2 个周日 02:00 本地标准时 (= 07:00 UTC)
//   结束 = 11 月第 1 个周日 02:00 本地夏令时 (= 06:00 UTC)
// 纽约: 冬令时 UTC-5 (EST) / 夏令时 UTC-4 (EDT)
int ParseHHMM(string s)
  {
   int p = StringFind(s, ":");
   if(p <= 0) return -1;
   int h = (int)StringToInteger(StringSubstr(s, 0, p));
   int m = (int)StringToInteger(StringSubstr(s, p + 1));
   if(h < 0 || h > 23 || m < 0 || m > 59) return -1;
   return h * 60 + m;
  }

// 某年某月的第 n 个周日 (00:00)
datetime NthSunday(int year, int month, int n)
  {
   MqlDateTime d;
   ZeroMemory(d);
   d.year = year; d.mon = month; d.day = 1;
   datetime first = StructToTime(d);
   MqlDateTime f;
   TimeToStruct(first, f);            // f.day_of_week: 0=周日
   int day = 1 + ((7 - f.day_of_week) % 7) + (n - 1) * 7;
   ZeroMemory(d);
   d.year = year; d.mon = month; d.day = day;
   return StructToTime(d);
  }

bool IsUSDST(datetime utc)
  {
   MqlDateTime u;
   TimeToStruct(utc, u);
   datetime dstStart = NthSunday(u.year, 3, 2)  + 7 * 3600;   // 07:00 UTC
   datetime dstEnd   = NthSunday(u.year, 11, 1) + 6 * 3600;   // 06:00 UTC
   return (utc >= dstStart && utc < dstEnd);
  }

// 服务器 → UTC → 纽约本地 (返回"伪 UTC", 只用于取年月日时分)
datetime ToNY(datetime serverT)
  {
   long utc = (long)serverT - (long)g_serverGmtSec;
   int  off = IsUSDST((datetime)utc) ? (-4 * 3600) : (-5 * 3600);
   return (datetime)(utc + off);
  }

// 服务器时区: auto = 用 TimeCurrent() 与 TimeGMT() 的差值 (按 15 分钟取整); 否则用输入的小时数
void UpdateServerOffset()
  {
   string s = InpServerGMTOff;
   StringTrimLeft(s);
   StringTrimRight(s);
   if(StringLen(s) > 0 && StringCompare(s, "auto", false) != 0)
     {
      g_serverGmtSec = (int)MathRound(StringToDouble(s) * 3600.0);
     }
   else
     {
      long diff = (long)TimeTradeServer() - (long)TimeGMT();
      g_serverGmtSec = (int)(MathRound((double)diff / 900.0) * 900);
     }
   g_lastOffsetCalc = TimeTradeServer();
  }

bool InRTH(datetime serverT)
  {
   if(!InpRthOnly) return true;
   if(serverT == 0) return false;
   if(_Period >= PERIOD_D1) return true;   // 日线及以上无"时段"概念, 一律算入
   MqlDateTime t;
   TimeToStruct(ToNY(serverT), t);
   int m = t.hour * 60 + t.min;
   return (m >= g_rthStartMin && m < g_rthEndMin);
  }

// RTH 会话标识 (纽约日期)
long RthSession(datetime serverT)
  {
   MqlDateTime t;
   TimeToStruct(ToNY(serverT), t);
   return (long)t.year * 10000 + t.mon * 100 + t.day;
  }

//------------------------------ 指标计算 ------------------------------//
// ATR14 (手算, 不建指标句柄, 避免 CopyBuffer 同步问题)
double CalcATR(int shift)
  {
   double sum = 0.0;
   int    n   = 0;
   for(int i = shift; i < shift + 14; i++)
     {
      double h  = iHigh (_Symbol, _Period, i);
      double l  = iLow  (_Symbol, _Period, i);
      double pc = iClose(_Symbol, _Period, i + 1);
      if(h <= 0 || l <= 0 || pc <= 0) continue;
      double tr = MathMax(h - l, MathMax(MathAbs(h - pc), MathAbs(l - pc)));
      sum += tr;
      n++;
     }
   return (n > 0) ? sum / n : 0.0;
  }

// 某根K线在"当前 RTH 会话"内的序号 (会话第一根 = 1; 非 RTH 返回 0)
//   Pine: newDay = ta.change(time("D")) != 0 → count=1, 否则 count+=1
//   本版: 日界改为"纽约日期", 且只统计 RTH 时段的K线
int DayCount(int shift)
  {
   datetime t = iTime(_Symbol, _Period, shift);
   if(t == 0) return 0;
   if(!InRTH(t)) return 0;

   long ses = RthSession(t);
   int  cnt = 0;
   for(int i = shift; i < shift + 3000; i++)
     {
      datetime ti = iTime(_Symbol, _Period, i);
      if(ti == 0) break;
      if(!InRTH(ti)) break;             // 出了 RTH 就断开
      if(RthSession(ti) != ses) break;  // 跨日
      cnt++;
     }
   return cnt;
  }

// EMA 值缓存 (索引 = shift)
double   g_emaVal[];              // RTH 模式 EMA (只用 RTH 收盘价推进)
double   g_emaFull[];             // 全时段标准 EMA (每根K线都推进)
bool     g_emaRth[];              // 该K线是否属于 RTH (决定是否画该段)
int      g_emaMode  = 0;          // 0=RTH 显示 RTH-EMA, 1=ETH 显示全时段 EMA
int      g_emaOldest = 0;
bool     g_emaReady  = false;

// 计算 [0, oldestShift] 的两套 EMA
//   g_emaVal  : 只用 RTH 收盘价推进, 非 RTH 保持上一值 (RTH 模式显示)
//   g_emaFull : 每根K线都推进 (标准全时段 EMA, ETH 模式显示)
void ComputeEMA(int oldestShift)
  {
   g_emaReady = false;
   if(InpEmaLen < 1) return;
   int warm = InpEmaLen * 4;
   int startShift = oldestShift + warm;

   // 种子1: RTH (只取 RTH 根)
   double seed = 0.0;
   int    n    = 0;
   for(int i = startShift; i < startShift + InpEmaLen * 20 && i > 0 && n < InpEmaLen; i++)
     {
      datetime ti = iTime(_Symbol, _Period, i);
      if(ti == 0) break;
      if(!InRTH(ti)) continue;
      double c = iClose(_Symbol, _Period, i);
      if(c <= 0) continue;
      seed += c;
      n++;
     }

   // 种子2: 全时段 (不过滤, 标准 EMA)
   double seedF = 0.0;
   int    nF    = 0;
   for(int i = startShift; i < startShift + InpEmaLen && i >= 0; i++)
     {
      double c = iClose(_Symbol, _Period, i);
      if(c <= 0) continue;
      seedF += c;
      nF++;
     }

   if(n == 0) return;

   ArrayResize(g_emaVal,  oldestShift + 1);
   ArrayResize(g_emaFull, oldestShift + 1);
   ArrayResize(g_emaRth,  oldestShift + 1);
   ArrayInitialize(g_emaVal,  0.0);
   ArrayInitialize(g_emaFull, 0.0);
   ArrayInitialize(g_emaRth,  0);

   double val  = seed / n;
   double valF = (nF > 0) ? seedF / nF : seed / n;
   double k    = 2.0 / (InpEmaLen + 1.0);
   int    from = startShift - InpEmaLen + 1;
   if(from < 0) from = 0;

   for(int i = from; i >= 0; i--)     // 由老到新推进
     {
      datetime ti = iTime(_Symbol, _Period, i);
      bool     rth = InRTH(ti);
      double   c   = iClose(_Symbol, _Period, i);
      if(c > 0)
        {
         if(rth) val = c * k + val * (1.0 - k);       // RTH-EMA: 只在 RTH 推进
         valF = c * k + valF * (1.0 - k);             // 全时段 EMA: 每根都推进
        }
      if(i <= oldestShift)
        {
         g_emaVal[i]  = val;
         g_emaFull[i] = valF;
         g_emaRth[i]  = rth;
        }
     }
   g_emaOldest = oldestShift;
   g_emaReady  = true;
  }

// 画 EMA (EA 无 plot, 用逐段 OBJ_TREND 连接)
void DrawEMA(int oldestShift)
  {
   if(!InpShowEma)
     {
      ObjectsDeleteAll(0, g_prefix + "EMA_");
      return;
     }
   if(!g_emaReady) return;

   bool useFull = (g_emaMode == 1);
   int  size    = useFull ? ArraySize(g_emaFull) : ArraySize(g_emaVal);
   if(size < 2 || ArraySize(g_emaRth) < 2) return;

   double src[];
   ArrayResize(src, size);
   if(useFull) ArrayCopy(src, g_emaFull, 0, 0, size);
   else        ArrayCopy(src, g_emaVal,  0, 0, size);

   // 斜率判定: ETH 模式取最近两根; RTH 模式取最近两根 RTH 的 EMA 值
   // (RTH 模式下非 RTH 段是"保持值", 不能用于判斜率)
   double v0 = 0.0, v1 = 0.0;
   int    found = 0;
   if(useFull)
     {
      if(size >= 2 && src[0] > 0 && src[1] > 0) { v0 = src[0]; v1 = src[1]; found = 2; }
     }
   else
     {
      for(int i = 0; i < size && found < 2; i++)
        {
         if(!g_emaRth[i]) continue;
         if(found == 0) v0 = src[i];
         else           v1 = src[i];
         found++;
        }
     }
   bool  rising = (found == 2) ? (v0 > v1) : true;
   color clr    = rising ? InpEmaUpColor : InpEmaDnColor;

   int segCount = 0;
   for(int i = oldestShift - 1; i >= 0; i--)     // 老 → 新
     {
      if(i + 1 >= size) continue;
      if(!useFull && (!g_emaRth[i] || !g_emaRth[i + 1])) continue;   // RTH 模式: 非 RTH 断开
      datetime t1 = iTime(_Symbol, _Period, i + 1);
      datetime t2 = iTime(_Symbol, _Period, i);
      double   p1 = src[i + 1];
      double   p2 = src[i];
      if(t1 == 0 || t2 == 0 || p1 <= 0 || p2 <= 0) continue;

      string name = g_prefix + "EMA_" + IntegerToString(segCount);
      if(ObjectFind(0, name) < 0)
        {
         if(!ObjectCreate(0, name, OBJ_TREND, 0, t1, p1, t2, p2)) continue;
         ObjectSetInteger(0, name, OBJPROP_WIDTH, 2);
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
        }
      else
        {
         ObjectMove(0, name, 0, t1, p1);
         ObjectMove(0, name, 1, t2, p2);
        }
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
      segCount++;
     }
   // 清理多余段
   for(int i = segCount; i < segCount + 300; i++)
     {
      string name = g_prefix + "EMA_" + IntegerToString(i);
      if(ObjectFind(0, name) >= 0) ObjectDelete(0, name);
     }
  }

// 画当日K线计数标注 (仅可见区, 与 Pine 的 inView 等价)
void DrawCountLabels(int oldestShift)
  {
   ObjectsDeleteAll(0, g_prefix + "CNT_");
   if(InpShowEvery < 1) return;

   int  idx      = 0;
   bool havePrev = false;
   int  prevCount = 0;
   long prevSes   = 0;

   for(int i = oldestShift; i >= 0; i--)          // 老 → 新
     {
      datetime t = iTime(_Symbol, _Period, i);
      if(t == 0) continue;
      if(!InRTH(t))                               // 非 RTH: 不计数, 并断开连续性
        {
         havePrev = false;
         continue;
        }

      long ses = RthSession(t);
      int count;
      if(!havePrev)             count = DayCount(i);   // 可见区最老一根, 回溯本会话序号
      else if(ses != prevSes)   count = 1;             // 新会话
      else                      count = prevCount + 1;
      prevCount = count;
      prevSes   = ses;
      havePrev  = true;
      if(count <= 0) continue;

      if(count % InpShowEvery != 0) continue;
      if(idx >= 700) break;      // 与 Pine 的 max_labels_count 同理, 防止对象过多

      double hi  = iHigh(_Symbol, _Period, i);
      double lo  = iLow (_Symbol, _Period, i);
      double cl  = iClose(_Symbol, _Period, i);
      if(hi <= 0 || lo <= 0) continue;

      double atr = CalcATR(i + 1);
      double pad = MathMax(atr * InpPadFactor, MathMax((hi - lo) * 0.5, lo * 0.0002));

      bool   highlight = (count == 18 || count == 40);
      color  txtCol;
      if(highlight)                       txtCol = clrRed;
      else if(InpColorByTrend)            txtCol = (g_emaReady && i <= g_emaOldest && cl > g_emaVal[i]) ? clrGreen : clrRed;
      else                                txtCol = InpTextColor;

      string name = g_prefix + "CNT_" + IntegerToString(idx++);
      if(ObjectCreate(0, name, OBJ_TEXT, 0, t, lo - pad))
        {
         ObjectSetString (0, name, OBJPROP_TEXT, IntegerToString(count));
         ObjectSetString (0, name, OBJPROP_FONT, highlight ? "Arial Bold" : "Arial");
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE, Font(highlight ? 10 : 8));
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_UPPER);   // 文字挂在点位下方, 水平居中
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
         ObjectSetInteger(0, name, OBJPROP_BACK, false);
         ObjectSetInteger(0, name, OBJPROP_COLOR, txtCol);
        }
     }
  }

// 统一重绘 EMA + 计数标注
void RedrawAnnotations()
  {
   int firstVisible = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   int oldest       = (int)MathMax(firstVisible, 1);
   if(oldest > InpLookbackBars) oldest = InpLookbackBars;
   if(oldest < 1) oldest = 1;      // EMA 需要至少 2 个点

   ComputeEMA(oldest);
   DrawEMA(oldest);
   DrawCountLabels(oldest);
   ChartRedraw(0);
  }

//------------------------------ 缺口 (Pine box) ------------------------------//
// 摆动点状态 (Pine 的 var 变量)
datetime g_shLastBar = 0;    double g_shHighPx = 0.0;  double g_shMaxCls = 0.0;  bool g_shBroken = false;
datetime g_slLastBar = 0;    double g_slLowPx  = 0.0;  double g_slMinCls = 0.0;  bool g_slBroken = false;

string NextGapName() { return g_prefix + "GAP_" + IntegerToString(g_gapSeq++); }

void RemoveGapAt(int i)
  {
   if(g_gaps[i].name != "")
      ObjectDelete(0, g_gaps[i].name);
   int n = ArraySize(g_gaps);
   for(int k = i; k < n - 1; k++) g_gaps[k] = g_gaps[k + 1];
   if(n > 0) ArrayResize(g_gaps, n - 1);
  }

// 用记录里的当前值刷新矩形对象 (若对象尚未创建则跳过)
void RefreshGapObject(GapRec &g)
  {
   if(g.name == "") return;
   datetime lt = g.leftT;
   datetime rt = g.isUp ? g.topT : g.botT;
   double   tp = MathMax(g.top, g.bot);
   double   bt = MathMin(g.top, g.bot);
   if(rt < lt) rt = lt;
   ObjectMove(0, g.name, 0, lt, tp);
   ObjectMove(0, g.name, 1, rt, bt);
  }

// 创建矩形对象 (记录里已有最终 top/bot/right)
void CreateGapObject(int i)
  {
   GapRec g = g_gaps[i];
   string name = NextGapName();
   datetime lt = g.leftT;
   datetime rt = g.isUp ? g.topT : g.botT;
   if(rt < lt) rt = lt;
   double tp = MathMax(g.top, g.bot);
   double bt = MathMin(g.top, g.bot);
   if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, lt, tp, rt, bt)) return;
   ObjectSetInteger(0, name, OBJPROP_COLOR, BlendColor(g.isUp ? InpBullGapColor : InpBearGapColor,
                                                       ChartBg(), InpGapOpacity));
   ObjectSetInteger(0, name, OBJPROP_FILL, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   g_gaps[i].name = name;
  }

// 单根"已收线K线"的状态机推进 (s = 该K线在 MT5 的 shift; Pine 的 [0] == 此处 s)
//   withObjects=false: 历史回放模式, 只为存活缺口在结束时建对象
void ProcessClosedBar(int s, bool withObjects)
  {
   if(s < 1) return;

   double h0 = iHigh(_Symbol,  _Period, s);
   double l0 = iLow(_Symbol,   _Period, s);
   double c0 = iClose(_Symbol, _Period, s);
   double o0 = iOpen(_Symbol,  _Period, s);
   double h1 = iHigh(_Symbol,  _Period, s + 1);
   double l1 = iLow(_Symbol,   _Period, s + 1);
   double h2 = iHigh(_Symbol,  _Period, s + 2);
   double l2 = iLow(_Symbol,   _Period, s + 2);
   double c1 = iClose(_Symbol, _Period, s + 1);
   double c2 = iClose(_Symbol, _Period, s + 2);
   if(h0 <= 0 || l0 <= 0 || c0 <= 0) return;

   // ① 摆动高低点: high[1] > high[2] && high[1] > high[0]
   bool pivotHigh = (h1 > h2 && h1 > h0 && h2 > 0);
   bool pivotLow  = (l1 < l2 && l1 < l0 && l2 > 0);

   if(pivotHigh)
     {
      g_shLastBar = iTime(_Symbol, _Period, s + 1);
      g_shHighPx  = h1;
      g_shMaxCls  = MathMax(c2, MathMax(c1, c0));
      g_shBroken  = false;
     }
   if(pivotLow)
     {
      g_slLastBar = iTime(_Symbol, _Period, s + 1);
      g_slLowPx   = l1;
      g_slMinCls  = MathMin(c2, MathMin(c1, c0));
      g_slBroken  = false;
     }

   // ② 收盘价突破摆动高点 → 立刻开一个上涨缺口 (上沿先取突破当根收盘价)
   if(g_shHighPx > 0 && !g_shBroken && c0 > g_shHighPx)
     {
      g_shBroken = true;
      if(InpShowGap)
        {
         GapRec g;
         g.name  = "";
         g.isUp  = true;
         g.top   = c0;
         g.bot   = g_shMaxCls;
         g.leftT = g_shLastBar;
         g.topT  = iTime(_Symbol, _Period, s);
         g.botT  = g.topT;
         g.phase = 0;
         int n = ArraySize(g_gaps);
         ArrayResize(g_gaps, n + 1);
         g_gaps[n] = g;
        }
     }

   // ③ 收盘价跌破摆动低点 → 立刻开一个下跌缺口 (下沿先取跌破当根收盘价)
   if(g_slLowPx > 0 && !g_slBroken && c0 < g_slLowPx)
     {
      g_slBroken = true;
      if(InpShowGap)
        {
         GapRec g;
         g.name  = "";
         g.isUp  = false;
         g.top   = g_slMinCls;
         g.bot   = c0;
         g.leftT = g_slLastBar;
         g.topT  = iTime(_Symbol, _Period, s);
         g.botT  = g.topT;
         g.phase = 0;
         int n = ArraySize(g_gaps);
         ArrayResize(g_gaps, n + 1);
         g_gaps[n] = g;
        }
     }

   // ④ 跟踪所有缺口: 先扩张/收缩, 收缩到 0 则删除
   if(!InpShowGap) return;
   for(int i = ArraySize(g_gaps) - 1; i >= 0; i--)
     {
      GapRec g = g_gaps[i];
      if(g.isUp)
        {
         if(g.phase == 0)
           {
            if(l0 < l1 && c0 <= o0)        // 第一根回调K线 → 转入收缩
              {
               g.phase = 1;
               g.top   = c0;
               g.topT  = iTime(_Symbol, _Period, s);
              }
            else if(c0 > g.top)            // 扩张: 上沿跟随最高收盘价
              {
               g.top  = c0;
               g.topT = iTime(_Symbol, _Period, s);
              }
           }
         else if(c0 < g.top)               // 收缩: 上沿跟随更低收盘价
           {
            g.top  = c0;
            g.topT = iTime(_Symbol, _Period, s);
           }
         g_gaps[i] = g;
         if(g.top <= g.bot)
           {
            RemoveGapAt(i);
            continue;
           }
        }
      else
        {
         if(g.phase == 0)
           {
            if(h0 > h1 && c0 >= o0)        // 第一根反弹K线 → 转入收缩
              {
               g.phase = 1;
               g.bot   = c0;
               g.botT  = iTime(_Symbol, _Period, s);
              }
            else if(c0 < g.bot)            // 扩张: 下沿跟随最低收盘价
              {
               g.bot  = c0;
               g.botT = iTime(_Symbol, _Period, s);
              }
           }
         else if(c0 > g.bot)               // 收缩: 下沿跟随更高收盘价
           {
            g.bot  = c0;
            g.botT = iTime(_Symbol, _Period, s);
           }
         g_gaps[i] = g;
         if(g.bot >= g.top)
           {
            RemoveGapAt(i);
            continue;
           }
        }

      if(withObjects)
        {
         if(g_gaps[i].name == "") CreateGapObject(i);
         else                     RefreshGapObject(g_gaps[i]);
        }
     }
  }

// 启动时回放历史, 重建缺口 (Pine 每根K线跑一次, 这里按终态重建)
void RebuildGaps()
  {
   g_gapSeq = 0;
   ArrayResize(g_gaps, 0);
   ObjectsDeleteAll(0, g_prefix + "GAP_");

   g_shLastBar = 0; g_shHighPx = 0.0; g_shMaxCls = 0.0; g_shBroken = false;
   g_slLastBar = 0; g_slLowPx  = 0.0; g_slMinCls = 0.0; g_slBroken = false;

   int lookback = InpLookbackBars;
   int bars     = Bars(_Symbol, _Period);
   if(lookback > bars - 3) lookback = (int)MathMax(1, bars - 3);

   for(int s = lookback; s >= 1; s--)
      ProcessClosedBar(s, false);

   // 回放结束, 为存活缺口建对象
   for(int i = 0; i < ArraySize(g_gaps); i++)
      if(g_gaps[i].name == "") CreateGapObject(i);
  }

//------------------------------ 交易 ------------------------------//
// 方向由"止损线 vs 现价"判定: 线在价格下方 → 做多; 线在价格上方 → 做空
int Side()
  {
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(g_slPrice <= 0.0 || bid <= 0.0) return DIR_FLAT;
   if(g_slPrice < bid) return DIR_UP;
   if(g_slPrice > bid) return DIR_DOWN;
   return DIR_FLAT;
  }

// 当前品种是否有持仓
bool HasPositions()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
      if(PositionGetSymbol(i) == _Symbol) return true;
   return false;
  }

// 把止损线对准指定K线 (shift=1 已收线, shift=0 正在进行的K线)
//   阳线 (close >= open) → 线 = 该K线最低价 (线在下方 → 做多止损)
//   阴线 (close <  open) → 线 = 该K线最高价 (线上方 → 做空止损)
void SnapSLToBar(int shift)
  {
   double o = iOpen (_Symbol, _Period, shift);
   double c = iClose(_Symbol, _Period, shift);
   double h = iHigh (_Symbol, _Period, shift);
   double l = iLow  (_Symbol, _Period, shift);
   if(h <= 0 || l <= 0 || c <= 0) return;

   g_slPrice = NormalizeDouble((c >= o) ? l : h, _Digits);
   if(ObjectFind(0, SLName()) >= 0)
     {
      ObjectSetDouble (0, SLName(), OBJPROP_PRICE, g_slPrice);
      ObjectSetInteger(0, SLName(), OBJPROP_SELECTED, false);
     }
  }

void SnapSLToLastBar() { SnapSLToBar(1); }

// 当前品种是否有挂单
bool HasPendingOrders()
  {
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0) continue;
      if(OrderGetString(ORDER_SYMBOL) == _Symbol) return true;
     }
   return false;
  }

// 空仓且无挂单时: 止损线自动跟随最近一根已收线K线
//   锁定 (LOCK) / 有持仓 / 有挂单 → 都不跟随
void AutoFollowSL()
  {
   if(g_slLocked) return;
   if(HasPositions()) return;
   if(HasPendingOrders()) return;
   SnapSLToLastBar();
  }

// CANCEL: 撤销当前品种全部挂单
void CancelAllPending()
  {
   int removed = 0, failed = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;

      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);
      req.action = TRADE_ACTION_REMOVE;
      req.order  = ticket;

      if(OrderSend(req, res) && (res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_PLACED)) removed++;
      else
        {
         failed++;
         Print("[PATools] 撤单失败 ticket=", ticket, " retcode=", res.retcode, " ", res.comment);
        }
     }
   Print("[PATools] 当前品种(", _Symbol, ")撤单完成: 成功=", removed, " 失败=", failed);
  }

// RESET: 无论有无持仓, 强制把止损线重置到"正在进行的那根K线"的低/高价
void ResetSL()
  {
   SnapSLToBar(0);
   LayoutUI();
   UpdateUI();
  }

// 止损线微调: dir=+1 上移, -1 下移; 步长 = 上一根已收线K线的振幅 (high-low)
void MoveSLOneBar(int dir)
  {
   double h = iHigh(_Symbol, _Period, 1);
   double l = iLow (_Symbol, _Period, 1);
   double step = h - l;
   if(step <= 0.0)                      // 极端情况 (数据缺失/一字线) 退化为当前K线振幅
     {
      h = iHigh(_Symbol, _Period, 0);
      l = iLow (_Symbol, _Period, 0);
      step = h - l;
     }
   if(step <= 0.0)
     {
      Print("[PATools] 无法取得K线振幅, 止损线未移动");
      return;
     }

   double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tick <= 0.0) tick = _Point;

   double p = g_slPrice + dir * step;
   p = MathRound(p / tick) * tick;      // 对齐 tick, 保证是合法报价
   if(p < tick) p = tick;
   g_slPrice = NormalizeDouble(p, _Digits);

   if(ObjectFind(0, SLName()) >= 0)
     {
      ObjectSetDouble (0, SLName(), OBJPROP_PRICE, g_slPrice);
      ObjectSetInteger(0, SLName(), OBJPROP_SELECTED, false);
     }
   LayoutUI();
   UpdateUI();
   Print("[PATools] 止损线微调: 方向=", (dir > 0 ? "上" : "下"),
         " 步长=", DoubleToString(step, _Digits),
         " 新位置=", DoubleToString(g_slPrice, _Digits));
  }

//------------------------------ 自动推平保 ------------------------------//
// 每笔仓位的 1R 记录 (按 ticket 存 GlobalVariable), 推保后仍能据此判断后续
string RKey(ulong ticket) { return g_prefix + "R_" + IntegerToString((long)ticket); }

// 取该仓位的 1R; 首次见到时用 |开仓价 − 当前SL| 计算并固化
double GetPositionR(ulong ticket, double entry, double sl)
  {
   string key = RKey(ticket);
   if(GlobalVariableCheck(key)) return GlobalVariableGet(key);
   double r = MathAbs(entry - sl);
   if(sl <= 0.0 || r <= 0.0) return 0.0;   // SL 未设或已等于开仓价 → 无法确定 R
   GlobalVariableSet(key, r);
   return r;
  }

// 修改单笔仓位的 SL (TP 保持不变)
bool MovePositionSL(ulong ticket, double newSL)
  {
   if(!PositionSelectByTicket(ticket)) return false;
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action   = TRADE_ACTION_SLTP;
   req.position = ticket;
   req.symbol   = _Symbol;
   req.sl       = NormalizeDouble(newSL, _Digits);
   req.tp       = PositionGetDouble(POSITION_TP);

   if(OrderSend(req, res) && (res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_PLACED))
      return true;
   Print("[PATools] 改SL失败 ticket=", ticket, " retcode=", res.retcode, " ", res.comment);
   return false;
  }

// 扫描当前品种持仓: 浮盈 >= 1R 且尚未保本 → SL 移到开仓价
void CheckAutoBE()
  {
   if(!g_autoBE) return;
   double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tick <= 0.0) tick = _Point;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0.0 || ask <= 0.0) return;
   double tol = tick * 0.5;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

      long   type  = PositionGetInteger(POSITION_TYPE);
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl    = PositionGetDouble(POSITION_SL);

      double r = GetPositionR(ticket, entry, sl);
      if(r <= 0.0) continue;

      if(type == POSITION_TYPE_BUY)
        {
         if(sl > 0.0 && sl >= entry - tol) continue;          // 已在保本或更好
         if(bid - entry < r) continue;                        // 浮盈未达 1R
         if(MovePositionSL(ticket, entry))
            Print("[PATools] 推平保(多): ticket=", ticket,
                  " 浮盈=", DoubleToString(bid - entry, _Digits),
                  " R=", DoubleToString(r, _Digits));
        }
      else
         if(type == POSITION_TYPE_SELL)
           {
            if(sl > 0.0 && sl <= entry + tol) continue;
            if(entry - ask < r) continue;
            if(MovePositionSL(ticket, entry))
               Print("[PATools] 推平保(空): ticket=", ticket,
                     " 浮盈=", DoubleToString(entry - ask, _Digits),
                     " R=", DoubleToString(r, _Digits));
           }
     }
  }

// 清理已平仓仓位的 1R 记录
void CleanupRRecords()
  {
   string pfx = g_prefix + "R_";
   int    len = StringLen(pfx);
   for(int i = GlobalVariablesTotal() - 1; i >= 0; i--)
     {
      string name = GlobalVariableName(i);
      if(StringFind(name, pfx) != 0) continue;
      long t = StringToInteger(StringSubstr(name, len));
      if(t <= 0 || !PositionSelectByTicket((ulong)t)) GlobalVariableDel(name);
     }
  }

ENUM_ORDER_TYPE_FILLING GetFillModeFor(string sym)
  {
   long mode = SymbolInfoInteger(sym, SYMBOL_FILLING_MODE);
   if((mode & SYMBOL_FILLING_FOK) != 0) return ORDER_FILLING_FOK;
   if((mode & SYMBOL_FILLING_IOC) != 0) return ORDER_FILLING_IOC;
   return ORDER_FILLING_RETURN;
  }
ENUM_ORDER_TYPE_FILLING GetFillMode() { return GetFillModeFor(_Symbol); }

// 手数 = 余额 × 风险% ÷ (止损距离对应的每手亏损)
double CalcLot(double entry, double sl)
  {
   double riskMoney = AccountInfoDouble(ACCOUNT_BALANCE) * g_riskPercent / 100.0;
   double dist      = MathAbs(entry - sl);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   if(dist <= 0.0 || tickSize <= 0.0 || tickValue <= 0.0) return 0.0;

   double raw = riskMoney * tickSize / (dist * tickValue);
   double lot = MathFloor(raw * MathPow(10, InpLotDecimals) + 1e-9) / MathPow(10, InpLotDecimals);

   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(step > 0.0) lot = MathFloor(lot / step + 1e-9) * step;

   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(vmax > 0.0 && lot > vmax) lot = MathFloor(vmax / (step > 0.0 ? step : 0.01)) * (step > 0.0 ? step : 0.01);

   if(lot < 0.0) lot = 0.0;
   return lot;
  }

// 拆两段: 两笔必须严格等量, 且都是 step 的整数倍
//   原实现 half = floor(lot/2/step)*step, 当 lot=0.3、step=0.1 时
//   half = floor(1.5)*0.1 = 0.1, 剩余 0.2 → 变成 1/3 与 2/3 的"翻倍"仓位
//   现改为: 先把总手数向下取到"偶数个 step", 再对半切, 保证 0.1/0.1 而不是 0.1/0.2
bool SplitLot(double lot, double &lot1, double &lot2)
  {
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(step <= 0.0) step = 0.01;

   int n = (int)MathRound(lot / step);     // 总手数 = n 个 step
   if((n % 2) != 0) n--;                   // 偶数化: 保证两段严格相等
   if(n < 2)
     {
      lot1 = NormalizeDouble(lot, 8);
      lot2 = 0.0;
      return false;
     }

   double half = NormalizeDouble((n / 2.0) * step, 8);
   if(half < vmin)
     {
      lot1 = NormalizeDouble(lot, 8);
      lot2 = 0.0;
      return false;
     }

   lot1 = half;
   lot2 = half;                            // 不用 lot-half 相减, 避免浮点尾差
   return true;
  }

void SendMarketOrder(int dir, double sl, double tp, double lot)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);

   req.action       = TRADE_ACTION_DEAL;
   req.symbol       = _Symbol;
   req.magic        = InpMagic;
   req.volume       = lot;
   req.sl           = NormalizeDouble(sl, _Digits);
   req.tp           = NormalizeDouble(tp, _Digits);
   req.deviation    = 20;
   req.type         = (dir == DIR_UP) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   req.type_filling = GetFillMode();
   req.type_time    = ORDER_TIME_GTC;
   req.comment      = InpOrderComment;
   req.price        = (dir == DIR_UP) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                                      : SymbolInfoDouble(_Symbol, SYMBOL_BID);

   if(!OrderSend(req, res) || (res.retcode != TRADE_RETCODE_DONE && res.retcode != TRADE_RETCODE_PLACED))
     {
      Alert("[PATools] 市价下单失败 retcode=", res.retcode, " ", res.comment);
      return;
     }
   Print("[PATools] 市价成交 ticket=", res.order, " ", (dir == DIR_UP ? "BUY" : "SELL"),
         " vol=", DoubleToString(lot, InpLotDecimals),
         " SL=", DoubleToString(sl, _Digits), " TP=", DoubleToString(tp, _Digits));
  }

void SendStopOrder(int dir, double price, double sl, double tp, double lot)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);

   req.action       = TRADE_ACTION_PENDING;
   req.symbol       = _Symbol;
   req.magic        = InpMagic;
   req.volume       = lot;
   req.price        = NormalizeDouble(price, _Digits);
   req.sl           = NormalizeDouble(sl, _Digits);
   req.tp           = NormalizeDouble(tp, _Digits);
   req.deviation    = 20;
   req.type         = (dir == DIR_UP) ? ORDER_TYPE_BUY_STOP : ORDER_TYPE_SELL_STOP;
   req.type_filling = GetFillMode();
   req.type_time    = ORDER_TIME_GTC;
   req.comment      = InpOrderComment;

   if(!OrderSend(req, res) || (res.retcode != TRADE_RETCODE_DONE && res.retcode != TRADE_RETCODE_PLACED))
     {
      Alert("[PATools] 突破单挂失败 retcode=", res.retcode, " ", res.comment);
      return;
     }
   Print("[PATools] 突破单挂成功 ticket=", res.order, " ", (dir == DIR_UP ? "BUY" : "SELL"), " STOP",
         " vol=", DoubleToString(lot, InpLotDecimals),
         " entry=", DoubleToString(price, _Digits),
         " SL=", DoubleToString(sl, _Digits), " TP=", DoubleToString(tp, _Digits));
  }

void SendLimitOrder(int dir, double price, double sl, double tp, double lot)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);

   req.action       = TRADE_ACTION_PENDING;
   req.symbol       = _Symbol;
   req.magic        = InpMagic;
   req.volume       = lot;
   req.price        = NormalizeDouble(price, _Digits);
   req.sl           = NormalizeDouble(sl, _Digits);
   req.tp           = NormalizeDouble(tp, _Digits);
   req.deviation    = 20;
   req.type         = (dir == DIR_UP) ? ORDER_TYPE_BUY_LIMIT : ORDER_TYPE_SELL_LIMIT;
   req.type_filling = GetFillMode();
   req.type_time    = ORDER_TIME_GTC;
   req.comment      = InpOrderComment;

   if(!OrderSend(req, res) || (res.retcode != TRADE_RETCODE_DONE && res.retcode != TRADE_RETCODE_PLACED))
     {
      Alert("[PATools] 限价单挂失败 retcode=", res.retcode, " ", res.comment);
      return;
     }
   Print("[PATools] 限价单挂成功 ticket=", res.order, " ", (dir == DIR_UP ? "BUY" : "SELL"), " LIMIT",
         " vol=", DoubleToString(lot, InpLotDecimals),
         " entry=", DoubleToString(price, _Digits),
         " SL=", DoubleToString(sl, _Digits), " TP=", DoubleToString(tp, _Digits));
  }

// MARKET: 市价开两笔, TP1 = 2R 一半, TP2 = 3R 一半; SL = 止损线
void PlaceMarket()
  {
   int dir = Side();
   if(dir == DIR_FLAT)
     {
      Alert("[PATools] 止损线未设置或与现价重合, 无法判定方向");
      return;
     }

   double entry = (dir == DIR_UP) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                                  : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl    = g_slPrice;
   if(entry <= 0.0) { Alert("[PATools] 现价无效"); return; }
   if(dir == DIR_UP   && sl >= entry) { Alert("[PATools] 做多要求止损线低于现价"); return; }
   if(dir == DIR_DOWN && sl <= entry) { Alert("[PATools] 做空要求止损线高于现价"); return; }

   double r   = MathAbs(entry - sl);
   double tp1 = (dir == DIR_UP) ? entry + InpTP1_R * r : entry - InpTP1_R * r;
   double tp2 = (dir == DIR_UP) ? entry + InpTP2_R * r : entry - InpTP2_R * r;

   double lot = CalcLot(entry, sl);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(lot < vmin)
     {
      Alert("[PATools] 计算手数 ", DoubleToString(lot, InpLotDecimals),
            " 小于最小手数 ", DoubleToString(vmin, InpLotDecimals), ", 拒绝下单");
      return;
     }

   double lot1, lot2;
   if(SplitLot(lot, lot1, lot2))
     {
      SendMarketOrder(dir, sl, tp1, lot1);
      SendMarketOrder(dir, sl, tp2, lot2);
      Print("[PATools] 两段建仓: 首段=", DoubleToString(lot1, InpLotDecimals), "手 TP=", DoubleToString(tp1, _Digits),
            " | 次段=", DoubleToString(lot2, InpLotDecimals), "手 TP=", DoubleToString(tp2, _Digits),
            " | 合计=", DoubleToString(lot1 + lot2, InpLotDecimals),
            "手 (风险计算手数=", DoubleToString(lot, InpLotDecimals), ")");
     }
   else
     {
      SendMarketOrder(dir, sl, tp1, lot1);
      Print("[PATools] 手数不足以等分两段, 已单笔下单 (", DoubleToString(lot1, InpLotDecimals),
            "手, TP=", DoubleToString(tp1, _Digits), ")");
     }
  }

// STOP: 最新已收线K线 High/Low ± 1 tick 挂突破单, 同样两段止盈
//   买单触发基准是 Ask, 点差会让它比图上的 Bid 提前触碰挂单价
//   → 挂单价 = High + 1point + 下单时的实时点差 (+ 额外 N tick)
void PlaceStop()
  {
   int dir = Side();
   if(dir == DIR_FLAT)
     {
      Alert("[PATools] 止损线未设置或与现价重合, 无法判定方向");
      return;
     }

   double lastHigh = iHigh(_Symbol, _Period, 1);
   double lastLow  = iLow (_Symbol, _Period, 1);
   if(lastHigh <= 0.0 || lastLow <= 0.0)
     {
      Alert("[PATools] 最新已收线K线数据无效");
      return;
     }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tick <= 0.0) tick = _Point;

   // 点差过滤: 点差异常时不挂单, 避免用错误的补偿值入场
   if(InpMaxSpreadTicks > 0)
     {
      double spreadTicks = (ask - bid) / tick;
      if(spreadTicks > (double)InpMaxSpreadTicks)
        {
         Alert("[PATools] 当前点差 ", DoubleToString(spreadTicks, 1), " tick 超过上限 ",
               IntegerToString(InpMaxSpreadTicks), ", 拒绝挂单");
         return;
        }
     }

   // 买单: 用"下单时的实时点差"补偿, 使触发点与图上的 Bid 对齐
   //   (卖单触发基准本来就是 Bid, 与图表一致, 不补偿)
   double spread = ask - bid;
   if(spread < 0.0) spread = 0.0;
   double comp  = (dir == DIR_UP) ? (spread + InpStopSpreadCompTicks * tick) : 0.0;
   double entry = (dir == DIR_UP) ? NormalizeDouble(lastHigh + _Point + comp, _Digits)
                                  : NormalizeDouble(lastLow  - _Point, _Digits);
   if(dir == DIR_UP)
      Print("[PATools] BUY STOP 点差补偿: 实时点差=", DoubleToString(spread, _Digits),
            " 额外=", IntegerToString(InpStopSpreadCompTicks), " tick",
            " 挂单价=", DoubleToString(entry, _Digits));
   double sl    = g_slPrice;

   if(dir == DIR_UP)
     {
      if(entry <= ask)                 { Alert("[PATools] 价格已高于突破价, 请改用 MARKET"); return; }
      if(sl >= entry)                  { Alert("[PATools] 做多要求止损线低于挂单价"); return; }
     }
   else
     {
      if(entry >= bid)                 { Alert("[PATools] 价格已低于突破价, 请改用 MARKET"); return; }
      if(sl <= entry)                  { Alert("[PATools] 做空要求止损线高于挂单价"); return; }
     }

   double r   = MathAbs(entry - sl);
   double tp1 = (dir == DIR_UP) ? entry + InpTP1_R * r : entry - InpTP1_R * r;
   double tp2 = (dir == DIR_UP) ? entry + InpTP2_R * r : entry - InpTP2_R * r;

   double lot  = CalcLot(entry, sl);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(lot < vmin)
     {
      Alert("[PATools] 计算手数 ", DoubleToString(lot, InpLotDecimals),
            " 小于最小手数 ", DoubleToString(vmin, InpLotDecimals), ", 拒绝挂单");
      return;
     }

   double lot1, lot2;
   if(SplitLot(lot, lot1, lot2))
     {
      SendStopOrder(dir, entry, sl, tp1, lot1);
      SendStopOrder(dir, entry, sl, tp2, lot2);
      Print("[PATools] 两段挂单: 首段=", DoubleToString(lot1, InpLotDecimals), "手 TP=", DoubleToString(tp1, _Digits),
            " | 次段=", DoubleToString(lot2, InpLotDecimals), "手 TP=", DoubleToString(tp2, _Digits),
            " | 合计=", DoubleToString(lot1 + lot2, InpLotDecimals),
            "手 (风险计算手数=", DoubleToString(lot, InpLotDecimals), ")");
     }
   else
     {
      SendStopOrder(dir, entry, sl, tp1, lot1);
      Print("[PATools] 手数不足以等分两段, 已单笔挂单 (", DoubleToString(lot1, InpLotDecimals),
            "手, TP=", DoubleToString(tp1, _Digits), ")");
     }
  }

// LMT: 按当前价挂限价单 (买=Bid−偏移, 卖=Ask+偏移), 消除市价滑点; 同样两段止盈
void PlaceLimit()
  {
   int dir = Side();
   if(dir == DIR_FLAT)
     {
      Alert("[PATools] 止损线未设置或与现价重合, 无法判定方向");
      return;
     }

   double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tick <= 0.0) tick = _Point;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0.0 || ask <= 0.0) { Alert("[PATools] 现价无效"); return; }

   double off   = InpLimitOffsetTicks * tick;
   double price = (dir == DIR_UP) ? (bid - off) : (ask + off);
   price = NormalizeDouble(price, _Digits);
   double sl = g_slPrice;

   if(dir == DIR_UP   && sl >= price) { Alert("[PATools] 做多要求止损线低于限价"); return; }
   if(dir == DIR_DOWN && sl <= price) { Alert("[PATools] 做空要求止损线高于限价"); return; }

   // 券商最小挂单距离: 买限价须低于 Ask, 卖限价须高于 Bid, 且距离不小于 STOPS_LEVEL
   long   stopsLvl = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minDist  = (double)stopsLvl * tick;
   if(dir == DIR_UP && (ask - price) < minDist)
     {
      Alert("[PATools] 限价距 Ask 仅 ", DoubleToString(ask - price, _Digits),
            ", 小于最小挂单距离 ", DoubleToString(minDist, _Digits),
            ", 请把 InpLimitOffsetTicks 调大");
      return;
     }
   if(dir == DIR_DOWN && (price - bid) < minDist)
     {
      Alert("[PATools] 限价距 Bid 仅 ", DoubleToString(price - bid, _Digits),
            ", 小于最小挂单距离 ", DoubleToString(minDist, _Digits),
            ", 请把 InpLimitOffsetTicks 调大");
      return;
     }

   double r   = MathAbs(price - sl);
   double tp1 = (dir == DIR_UP) ? price + InpTP1_R * r : price - InpTP1_R * r;
   double tp2 = (dir == DIR_UP) ? price + InpTP2_R * r : price - InpTP2_R * r;

   double lot  = CalcLot(price, sl);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(lot < vmin)
     {
      Alert("[PATools] 计算手数 ", DoubleToString(lot, InpLotDecimals),
            " 小于最小手数 ", DoubleToString(vmin, InpLotDecimals), ", 拒绝挂单");
      return;
     }

   double lot1, lot2;
   if(SplitLot(lot, lot1, lot2))
     {
      SendLimitOrder(dir, price, sl, tp1, lot1);
      SendLimitOrder(dir, price, sl, tp2, lot2);
      Print("[PATools] 两段限价单: 首段=", DoubleToString(lot1, InpLotDecimals), "手 TP=", DoubleToString(tp1, _Digits),
            " | 次段=", DoubleToString(lot2, InpLotDecimals), "手 TP=", DoubleToString(tp2, _Digits),
            " | 价格=", DoubleToString(price, _Digits),
            " | 合计=", DoubleToString(lot1 + lot2, InpLotDecimals),
            "手 (风险计算手数=", DoubleToString(lot, InpLotDecimals), ")");
     }
   else
     {
      SendLimitOrder(dir, price, sl, tp1, lot1);
      Print("[PATools] 手数不足以等分两段, 已单笔挂单 (", DoubleToString(lot1, InpLotDecimals),
            "手, TP=", DoubleToString(tp1, _Digits), ")");
     }
  }

// ALL: 平掉当前品种全部持仓
void CloseAllPositions()
  {
   int closed = 0, failed = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      string sym = PositionGetString(POSITION_SYMBOL);
      if(sym != _Symbol) continue;

      long   ptype = PositionGetInteger(POSITION_TYPE);
      double vol   = PositionGetDouble(POSITION_VOLUME);

      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);
      req.action       = TRADE_ACTION_DEAL;
      req.symbol       = sym;
      req.volume       = vol;
      req.position     = ticket;
      req.magic        = PositionGetInteger(POSITION_MAGIC);
      req.deviation    = 20;
      req.type_filling = GetFillModeFor(sym);
      if(ptype == POSITION_TYPE_BUY)
        {
         req.type  = ORDER_TYPE_SELL;
         req.price = SymbolInfoDouble(sym, SYMBOL_BID);
        }
      else
        {
         req.type  = ORDER_TYPE_BUY;
         req.price = SymbolInfoDouble(sym, SYMBOL_ASK);
        }

      if(OrderSend(req, res) && res.retcode == TRADE_RETCODE_DONE) closed++;
      else
        {
         failed++;
         Print("[PATools] 平仓失败 ticket=", ticket, " retcode=", res.retcode, " ", res.comment);
        }
     }
   Print("[PATools] 当前品种(", _Symbol, ")清仓完成: 成功=", closed, " 失败=", failed);
   AutoFollowSL();      // 已空仓 → 线回到最新收盘K线低/高价
   LayoutUI();
   UpdateUI();
  }

// HALF: 每个持仓砍半平仓, 砍半后不足最小手数则整笔平
void CloseHalfPositions()
  {
   int halfClosed = 0, fullClosed = 0, failed = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      string sym = PositionGetString(POSITION_SYMBOL);
      if(sym != _Symbol) continue;

      long   ptype = PositionGetInteger(POSITION_TYPE);
      double vol   = PositionGetDouble(POSITION_VOLUME);
      long   magic = PositionGetInteger(POSITION_MAGIC);

      double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      double vmin = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      if(step <= 0.0) step = 0.01;

      double half     = MathFloor((vol / 2.0) / step + 1e-9) * step;
      bool   fullClose = (half < vmin);

      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);
      req.action       = TRADE_ACTION_DEAL;
      req.symbol       = sym;
      req.position     = ticket;
      req.magic        = magic;
      req.volume       = fullClose ? vol : half;
      req.deviation    = 20;
      req.type_filling = GetFillModeFor(sym);
      if(ptype == POSITION_TYPE_BUY)
        {
         req.type  = ORDER_TYPE_SELL;
         req.price = SymbolInfoDouble(sym, SYMBOL_BID);
        }
      else
        {
         req.type  = ORDER_TYPE_BUY;
         req.price = SymbolInfoDouble(sym, SYMBOL_ASK);
        }

      if(OrderSend(req, res) && res.retcode == TRADE_RETCODE_DONE)
        {
         if(fullClose) fullClosed++;
         else          halfClosed++;
        }
      else
        {
         failed++;
         Print("[PATools] 平一半失败 ticket=", ticket, " retcode=", res.retcode, " ", res.comment);
        }
     }
   Print("[PATools] 当前品种(", _Symbol, ")平一半: 半平=", halfClosed, " 全平=", fullClosed, " 失败=", failed);
   if(!HasPositions())
     {
      AutoFollowSL();
      LayoutUI();
      UpdateUI();
     }
  }

// EVEN: 盈利仓位把 SL 推到入场价; 亏损仓位把 TP 拉到入场价 (价格回到入场即保本)
void DoEven()
  {
   int modified = 0, failed = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      string sym = PositionGetString(POSITION_SYMBOL);
      if(sym != _Symbol) continue;

      double open   = PositionGetDouble(POSITION_PRICE_OPEN);
      double profit = PositionGetDouble(POSITION_PROFIT);
      double sl     = PositionGetDouble(POSITION_SL);
      double tp     = PositionGetDouble(POSITION_TP);

      if(profit > 0.0) sl = open;
      else             tp = open;

      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);
      req.action   = TRADE_ACTION_SLTP;
      req.symbol   = sym;
      req.position = ticket;
      req.sl       = NormalizeDouble(sl, _Digits);
      req.tp       = NormalizeDouble(tp, _Digits);

      if(OrderSend(req, res) && res.retcode == TRADE_RETCODE_DONE) modified++;
      else
        {
         failed++;
         Print("[PATools] 推平保失败 ticket=", ticket, " retcode=", res.retcode, " ", res.comment);
        }
     }
   Print("[PATools] 推平保完成: 成功=", modified, " 失败=", failed);
  }

// RISK: 0.5 → 1 → 2 → 3 → 5 → 0.5
void CycleRisk()
  {
   int idx = 0;
   for(int i = 0; i < ArraySize(g_riskValues); i++)
      if(MathAbs(g_riskValues[i] - g_riskPercent) < 1e-9) { idx = i; break; }
   idx = (idx + 1) % ArraySize(g_riskValues);
   g_riskPercent = g_riskValues[idx];
   Print("[PATools] 风险比例切换为 ", DoubleToString(g_riskPercent, 2), "%");
  }

//------------------------------ UI ------------------------------//
datetime g_lastProcessedBar = 0;   // 已推进状态机的K线时间 (防重复处理)
datetime g_lastChartEvtMs   = 0;

string RiskText()
  {
   string s = DoubleToString(g_riskPercent, 2);
   int len = StringLen(s);
   while(len > 1 && StringGetCharacter(s, len - 1) == '0')
     {
      s = StringSubstr(s, 0, len - 1);
      len--;
     }
   if(len > 1 && StringGetCharacter(s, len - 1) == '.')
      s = StringSubstr(s, 0, len - 1);
   return s + "%";
  }

bool CreateUIButton(string name, int w, string text, color bg, string tip)
  {
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0)) return false;
     }
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, UI(w));
   ObjectSetInteger(0, name, OBJPROP_YSIZE, UI(24));
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, false);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, Font(8));
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetString (0, name, OBJPROP_FONT, "Arial");
   ObjectSetString (0, name, OBJPROP_TEXT, text);
   ObjectSetString (0, name, OBJPROP_TOOLTIP, tip);
   return true;
  }

void CreateAllButtons()
  {
   CreateUIButton(MarketName(), 100, "MARKET", C'140,140,140',
                  "市价下单: 止损=止损线, 止盈分两段 (2R 平一半 / 3R 平一半)");
   CreateUIButton(StopName(),   100, "STOP",   C'140,140,140',
                  "突破挂单: 最新已收线K线 High+1tick (多) / Low-1tick (空), SL=止损线, 两段止盈");
   CreateUIButton(LimitName(),  100, "LMT",    C'140,140,140',
                  "限价挂单 (回踩接货): 买=Bid、卖=Ask (可加 InpLimitOffsetTicks 偏移), SL=止损线, 两段止盈");
   CreateUIButton(RiskName(),    62, RiskText(), C'76,175,80',
                  "点击切换单笔风险: 0.5% → 1% → 2% → 3% → 5%");
   CreateUIButton(HalfName(),    70, "HALF",   C'38,120,160', "平掉当前品种每个持仓的一半");
   CreateUIButton(AllName(),     60, "ALL",    C'190,50,45',  "平掉当前品种全部持仓");
   CreateUIButton(EvenName(),    70, "EVEN",   C'120,85,165',
                  "推平保: 盈利仓位 SL 移到入场价; 亏损仓位 TP 移到入场价");
   CreateUIButton(CancelName(),  90, "CANCEL", C'230,140,20', "撤销当前品种全部挂单");
   CreateUIButton(ResetName(),   90, "RESET",  C'60,110,190',
                  "把止损线重置到正在进行的那根K线的低/高价 (有/无持仓都生效)");
   CreateUIButton(EmaBtnName(),  60, "RTH",    C'0,121,107',
                  "切换 EMA 模式: RTH = 仅常规时段推进 (默认) / ETH = 标准全时段 EMA");
   CreateUIButton(UpName(),      34, "▲",      C'90,96,104',
                  "止损线上移一根K线的振幅 (上一根已收线K线 high-low)");
   CreateUIButton(DownName(),    34, "▼",      C'90,96,104',
                  "止损线下移一根K线的振幅 (上一根已收线K线 high-low)");
   CreateUIButton(AutoName(),    60, "AUTO",   C'40,140,90',
                  "自动推平保开关: AUTO = 浮盈达 1R 自动把 SL 移到开仓价 / OFF = 关闭");
   CreateUIButton(LockName(),   106, "UNLOCK", C'90,120,150',
                  "止损线跟随开关: UNLOCK = 空仓时自动跟随最新已收线K线 / LOCK = 锁定不动");
   CreateInfoLabels();
  }

// 底部两个信息标签: 左=纽约时间, 右=当前K线收盘倒计时
void CreateInfoLabels()
  {
   if(ObjectFind(0, NytName()) < 0)   ObjectCreate(0, NytName(),   OBJ_LABEL, 0, 0, 0);
   if(ObjectFind(0, CdownName()) < 0) ObjectCreate(0, CdownName(), OBJ_LABEL, 0, 0, 0);

   ObjectSetInteger(0, NytName(), OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, NytName(), OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER);   // 右对齐, 向左延伸
   ObjectSetInteger(0, NytName(), OBJPROP_FONTSIZE, Font(9));
   ObjectSetInteger(0, NytName(), OBJPROP_COLOR, InpTextColor);
   ObjectSetInteger(0, NytName(), OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, NytName(), OBJPROP_HIDDEN, false);
   ObjectSetString (0, NytName(), OBJPROP_FONT, "Arial");
   ObjectSetString (0, NytName(), OBJPROP_TOOLTIP, "美国东部时间 (纽约, 自动处理夏令时)");

   ObjectSetInteger(0, CdownName(), OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, CdownName(), OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);  // 左对齐, 向右延伸
   ObjectSetInteger(0, CdownName(), OBJPROP_FONTSIZE, Font(9));
   ObjectSetInteger(0, CdownName(), OBJPROP_COLOR, InpTextColor);
   ObjectSetInteger(0, CdownName(), OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, CdownName(), OBJPROP_HIDDEN, false);
   ObjectSetString (0, CdownName(), OBJPROP_FONT, "Arial");
   ObjectSetString (0, CdownName(), OBJPROP_TOOLTIP, "当前K线距离收盘还有多久 (分:秒)");
  }

// 每秒刷新: 纽约时钟 + 收盘倒计时
void UpdateClockLabels()
  {
   datetime srvNow = TimeTradeServer();
   if(srvNow > 0)
      ObjectSetString(0, NytName(), OBJPROP_TEXT,
                      TimeToString(ToNY(srvNow), TIME_MINUTES | TIME_SECONDS));

   int    secs   = PeriodSeconds(_Period);
   datetime barOpen = iTime(_Symbol, _Period, 0);
   if(barOpen > 0 && secs > 0)
     {
      int left = (int)((long)barOpen + secs - (long)srvNow);
      if(left < 0)        left = 0;
      if(left > secs)     left = secs;
      int mm = left / 60;
      int ss = left % 60;
      ObjectSetString(0, CdownName(), OBJPROP_TEXT, StringFormat("%02d:%02d", mm, ss));
     }
  }

// 布局: 左 = RISK / HALF / ALL / EVEN, 右 = MARKET / STOP
//   垂直方向与止损线同一水平 (按钮中线对齐线的 Y 像素)
void LayoutUI()
  {
   int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   int btnH = UI(24);

   int px = 0, py = h / 2;
   if(!ChartTimePriceToXY(0, 0, iTime(_Symbol, _Period, 0), g_slPrice, px, py))
      py = h / 2;

   int y = py - btnH / 2;
   if(y < 0)        y = 0;
   if(y > h - btnH) y = h - btnH;

   int gap = UI(8);

   // 左组
   int x = UI(10);
   ObjectSetInteger(0, RiskName(), OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, RiskName(), OBJPROP_YDISTANCE, y);
   x += UI(62) + gap;

   ObjectSetInteger(0, HalfName(), OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, HalfName(), OBJPROP_YDISTANCE, y);
   x += UI(70) + gap;

   ObjectSetInteger(0, AllName(), OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, AllName(), OBJPROP_YDISTANCE, y);
   x += UI(60) + gap;

   ObjectSetInteger(0, EvenName(), OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, EvenName(), OBJPROP_YDISTANCE, y);

   // 右组 (右对齐: MARKET 在左, STOP 在右)
   int xStop = w - UI(10) - UI(100);
   int xMkt  = xStop - gap - UI(100);
   int xLmt  = xMkt  - gap - UI(100);
   ObjectSetInteger(0, LimitName(),  OBJPROP_XDISTANCE, xLmt);
   ObjectSetInteger(0, LimitName(),  OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, MarketName(), OBJPROP_XDISTANCE, xMkt);
   ObjectSetInteger(0, MarketName(), OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, StopName(),   OBJPROP_XDISTANCE, xStop);
   ObjectSetInteger(0, StopName(),   OBJPROP_YDISTANCE, y);

   // 中间: 止损线微调 [▲][▼], 每次移动一根K线振幅
   int mw     = UI(34);
   int mTot   = mw * 2 + gap;
   int xm     = (w - mTot) / 2;
   if(xm < UI(10)) xm = UI(10);
   int yLimit = h - UI(10) - btnH - gap - btnH;   // 避让底部行
   if(yLimit < 0) yLimit = 0;
   int yMid   = y;
   if(yMid > yLimit) yMid = yLimit;
   ObjectSetInteger(0, UpName(),   OBJPROP_XDISTANCE, xm);
   ObjectSetInteger(0, UpName(),   OBJPROP_YDISTANCE, yMid);
   ObjectSetInteger(0, DownName(), OBJPROP_XDISTANCE, xm + mw + gap);
   ObjectSetInteger(0, DownName(), OBJPROP_YDISTANCE, yMid);

   // 底部居中: [RTH] [AUTO] [LOCK] [CANCEL] [RESET]
   int bw    = UI(90);
   int ew    = UI(60);
   int aw    = UI(60);
   int lw    = UI(106);
   int bGap  = gap;
   int total = ew + bGap + aw + bGap + lw + bGap + bw * 2 + bGap;
   int xb    = (w - total) / 2;
   if(xb < UI(10)) xb = UI(10);
   int yb    = h - UI(10) - btnH;
   if(yb < 0) yb = 0;

   ObjectSetInteger(0, EmaBtnName(), OBJPROP_XDISTANCE, xb);
   ObjectSetInteger(0, EmaBtnName(), OBJPROP_YDISTANCE, yb);
   int xa = xb + ew + bGap;
   ObjectSetInteger(0, AutoName(),   OBJPROP_XDISTANCE, xa);
   ObjectSetInteger(0, AutoName(),   OBJPROP_YDISTANCE, yb);
   int xl = xa + aw + bGap;
   ObjectSetInteger(0, LockName(),   OBJPROP_XDISTANCE, xl);
   ObjectSetInteger(0, LockName(),   OBJPROP_YDISTANCE, yb);
   int xc = xl + lw + bGap;
   ObjectSetInteger(0, CancelName(), OBJPROP_XDISTANCE, xc);
   ObjectSetInteger(0, CancelName(), OBJPROP_YDISTANCE, yb);
   ObjectSetInteger(0, ResetName(),  OBJPROP_XDISTANCE, xc + bw + bGap);
   ObjectSetInteger(0, ResetName(),  OBJPROP_YDISTANCE, yb);

   // 信息标签: 左=纽约时间 (右对齐到 RTH 按钮左侧), 右=收盘倒计时 (左对齐到 RESET 右侧)
   int infoY = yb + UI(5);
   ObjectSetInteger(0, NytName(),   OBJPROP_XDISTANCE, xb - UI(10));
   ObjectSetInteger(0, NytName(),   OBJPROP_YDISTANCE, infoY);
   ObjectSetInteger(0, CdownName(), OBJPROP_XDISTANCE, xb + total + UI(10));
   ObjectSetInteger(0, CdownName(), OBJPROP_YDISTANCE, infoY);
  }

// 切换 EMA 显示模式: RTH (仅常规时段推进) / ETH (标准全时段)
void ToggleEmaMode()
  {
   g_emaMode = (g_emaMode == 0) ? 1 : 0;
   GlobalVariableSet(g_prefix + "emamode", (double)g_emaMode);
   DrawEMA(g_emaOldest);
   UpdateUI();
   ChartRedraw(0);
   Print("[PATools] EMA 模式切换为: ", (g_emaMode == 0) ? "RTH (仅常规时段)" : "ETH (全时段)");
  }

// 按钮文字/颜色随方向与风险档位刷新
void UpdateUI()
  {
   int side = Side();
   g_side = side;

   // 三个下单按钮统一使用 STP 的基准色 (不做深浅区分)
   color dealBg = (side == DIR_UP) ? C'76,175,80' : ((side == DIR_DOWN) ? C'244,67,54' : C'140,140,140');
   color dealFg = clrWhite;

   string mktText = (side == DIR_UP) ? "BUY MKT" : ((side == DIR_DOWN) ? "SELL MKT" : "--");
   ObjectSetString (0, MarketName(), OBJPROP_TEXT, mktText);
   ObjectSetInteger(0, MarketName(), OBJPROP_BGCOLOR, dealBg);
   ObjectSetInteger(0, MarketName(), OBJPROP_COLOR, dealFg);

   string stpText = (side == DIR_UP) ? "BUY STP" : ((side == DIR_DOWN) ? "SELL STP" : "--");
   ObjectSetString (0, StopName(), OBJPROP_TEXT, stpText);
   ObjectSetInteger(0, StopName(), OBJPROP_BGCOLOR, dealBg);
   ObjectSetInteger(0, StopName(), OBJPROP_COLOR, dealFg);

   string lmtText = (side == DIR_UP) ? "BUY LMT" : ((side == DIR_DOWN) ? "SELL LMT" : "--");
   ObjectSetString (0, LimitName(), OBJPROP_TEXT, lmtText);
   ObjectSetInteger(0, LimitName(), OBJPROP_BGCOLOR, dealBg);
   ObjectSetInteger(0, LimitName(), OBJPROP_COLOR, dealFg);

   ObjectSetString(0, RiskName(), OBJPROP_TEXT, RiskText());

   // 风险按钮按档位配色: 0.5 绿 → 1 黄 → 2 橙 → 3 红 → 5 深红
   color riskBg;
   if(g_riskPercent <= 0.5)      riskBg = C'76,175,80';
   else if(g_riskPercent <= 1.0) riskBg = C'255,193,7';
   else if(g_riskPercent <= 2.0) riskBg = C'245,124,0';
   else if(g_riskPercent <= 3.0) riskBg = C'230,74,25';
   else                          riskBg = C'160,20,20';
   ObjectSetInteger(0, RiskName(), OBJPROP_BGCOLOR, riskBg);
   ObjectSetInteger(0, RiskName(), OBJPROP_COLOR, (g_riskPercent <= 1.0) ? clrBlack : clrWhite);

   // EMA 模式按钮: RTH (青绿) / ETH (蓝灰)
   ObjectSetString (0, EmaBtnName(), OBJPROP_TEXT, (g_emaMode == 0) ? "RTH" : "ETH");
   ObjectSetInteger(0, EmaBtnName(), OBJPROP_BGCOLOR,
                    (g_emaMode == 0) ? C'0,121,107' : C'84,110,122');

   // 自动推平保开关: AUTO (绿) / OFF (灰)
   ObjectSetString (0, AutoName(), OBJPROP_TEXT, g_autoBE ? "AUTO" : "OFF");
   ObjectSetInteger(0, AutoName(), OBJPROP_BGCOLOR,
                    g_autoBE ? C'40,140,90' : C'110,110,110');
   ObjectSetInteger(0, AutoName(), OBJPROP_COLOR, clrWhite);

   // 止损线跟随开关: UNLOCK (蓝灰, 跟随中) / LOCK (琥珀, 已锁定)
   ObjectSetString (0, LockName(), OBJPROP_TEXT, g_slLocked ? "LOCK" : "UNLOCK");
   ObjectSetInteger(0, LockName(), OBJPROP_BGCOLOR,
                    g_slLocked ? C'230,150,30' : C'90,120,150');
   ObjectSetInteger(0, LockName(), OBJPROP_COLOR, clrWhite);

   ChartRedraw(0);
  }

//------------------------------ 止损线 ------------------------------//
void SaveSL()
  {
   string key = g_prefix + "SLPX";
   GlobalVariableTemp(key);
   GlobalVariableSet(key, g_slPrice);
  }

bool LoadSL()
  {
   string key = g_prefix + "SLPX";
   if(!GlobalVariableCheck(key)) return false;
   double v = GlobalVariableGet(key);
   if(v <= 0.0) return false;
   g_slPrice = v;
   return true;
  }

void CreateSLLine()
  {
   if(ObjectFind(0, SLName()) < 0)
      ObjectCreate(0, SLName(), OBJ_HLINE, 0, 0, g_slPrice);

   ObjectSetDouble (0, SLName(), OBJPROP_PRICE, g_slPrice);
   ObjectSetInteger(0, SLName(), OBJPROP_COLOR, InpSLColor);
   ObjectSetInteger(0, SLName(), OBJPROP_STYLE, STYLE_DASHDOT);
   ObjectSetInteger(0, SLName(), OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, SLName(), OBJPROP_SELECTABLE, true);    // 可拖动
   ObjectSetInteger(0, SLName(), OBJPROP_SELECTED, false);
   ObjectSetInteger(0, SLName(), OBJPROP_HIDDEN, false);
   ObjectSetInteger(0, SLName(), OBJPROP_BACK, false);
   ObjectSetString (0, SLName(), OBJPROP_TOOLTIP, "止损线 (可拖动): 线下=做多止损, 线上=做空止损; 同时用于仓位计算");
  }

void InitSLPrice()
  {
   if(LoadSL()) return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double atr = CalcATR(1);
   if(atr <= 0.0) atr = (bid > 0.0) ? bid * 0.002 : 10 * _Point;
   g_slPrice = NormalizeDouble(bid - 2.0 * atr, _Digits);
   if(g_slPrice <= 0.0) g_slPrice = NormalizeDouble(bid, _Digits);
  }

//------------------------------ 生命周期 ------------------------------//
int OnInit()
  {
   g_uiScale = InpUIScale;
   if(g_uiScale < 0.5) g_uiScale = 0.5;
   if(g_uiScale > 3.0) g_uiScale = 3.0;

   g_prefix = "PA_" + _Symbol + "_" + IntegerToString((int)Period()) + "_";

   // EMA 显示模式: 0=RTH (默认), 1=ETH; 记忆上次选择
   g_emaMode = 0;
   if(GlobalVariableCheck(g_prefix + "emamode"))
      g_emaMode = (GlobalVariableGet(g_prefix + "emamode") > 0.5) ? 1 : 0;

   // 自动推平保开关 (默认 ON)
   g_autoBE = true;
   if(GlobalVariableCheck(g_prefix + "autobe"))
      g_autoBE = (GlobalVariableGet(g_prefix + "autobe") > 0.5);

   // 止损线跟随锁定 (默认 UNLOCK = 跟随)
   g_slLocked = false;
   if(GlobalVariableCheck(g_prefix + "sllock"))
      g_slLocked = (GlobalVariableGet(g_prefix + "sllock") > 0.5);

   // RTH 参数解析
   int rs = ParseHHMM(InpRthStart);
   int re = ParseHHMM(InpRthEnd);
   g_rthStartMin = (rs >= 0) ? rs : 570;
   g_rthEndMin   = (re >= 0) ? re : 960;
   if(g_rthEndMin <= g_rthStartMin)
     {
      g_rthStartMin = 570;
      g_rthEndMin   = 960;
     }
   UpdateServerOffset();
   Print("[PATools] 服务器GMT偏移=", DoubleToString((double)g_serverGmtSec / 3600.0, 2), "h",
         InpRthOnly ? " | RTH=" + InpRthStart + "-" + InpRthEnd + " (纽约时间)" : " | RTH 过滤已关闭",
         " | 当前纽约时间=", TimeToString(ToNY(TimeCurrent()), TIME_DATE | TIME_MINUTES));

   // 风险档位归一化 (input 可能是任意值)
   g_riskPercent = InpRiskDefault;
   bool found = false;
   for(int i = 0; i < ArraySize(g_riskValues); i++)
      if(MathAbs(g_riskValues[i] - g_riskPercent) < 1e-9) { found = true; break; }
   if(!found) g_riskPercent = g_riskValues[0];

   ObjectsDeleteAll(0, g_prefix);   // 清理上次残留

   InitSLPrice();
   AutoFollowSL();          // 空仓时对齐最近一根收盘K线的低/高价
   CreateSLLine();
   CreateAllButtons();
   LayoutUI();
   UpdateUI();
   EventSetTimer(1);        // 秒级刷新底部时钟与收盘倒计时
   UpdateClockLabels();

   g_histReady = false;
   // 数据已就绪时立即回放 (周末/收市无 tick 也能看到缺口)
   if(Bars(_Symbol, _Period) > 10)
     {
      RebuildGaps();
      g_lastProcessedBar = iTime(_Symbol, _Period, 1);
      g_lastBarTime      = iTime(_Symbol, _Period, 0);
      RedrawAnnotations();
      g_histReady = true;
     }

   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
   ChartRedraw(0);
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   SaveSL();
   ObjectsDeleteAll(0, g_prefix);
   ChartRedraw(0);
  }

void OnTick()
  {
   // 首次 tick 再回放历史 (确保K线已加载)
   if(!g_histReady)
     {
      RebuildGaps();
      g_lastProcessedBar = iTime(_Symbol, _Period, 1);
      RedrawAnnotations();
      g_histReady = true;
      g_lastBarTime = iTime(_Symbol, _Period, 0);
      UpdateUI();
      return;
     }

   // 新K线: 推进一根已收线K线的状态机
   datetime bt = iTime(_Symbol, _Period, 0);
   if(bt == 0) return;
   if(bt != g_lastBarTime)
     {
      g_lastBarTime = bt;
      UpdateServerOffset();       // 服务器时区跨 DST 切换后自动跟随
      datetime closed = iTime(_Symbol, _Period, 1);
      if(closed != g_lastProcessedBar)
        {
         ProcessClosedBar(1, true);
         g_lastProcessedBar = closed;
        }
      RedrawAnnotations();
      AutoFollowSL();             // 空仓时线随最新收盘K线更新
      LayoutUI();                 // 线与按钮重新对齐
      UpdateUI();
     }

   CheckAutoBE();              // 浮盈达 1R 自动推平保

   if(Side() != g_side) { UpdateUI(); LayoutUI(); }
  }

// 定时器: 每秒刷新纽约时钟 + 收盘倒计时 + 检查推平保
void OnTimer()
  {
   UpdateClockLabels();
   CheckAutoBE();

   static datetime lastClean = 0;
   datetime now = TimeTradeServer();
   if(now > 0 && now - lastClean >= 60)
     {
      lastClean = now;
      CleanupRRecords();
     }
   ChartRedraw(0);
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_OBJECT_CLICK)
     {
      if(sparam == MarketName())
        {
         PlaceMarket();
         ObjectSetInteger(0, MarketName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == StopName())
        {
         PlaceStop();
         ObjectSetInteger(0, StopName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == LimitName())
        {
         PlaceLimit();
         ObjectSetInteger(0, LimitName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == HalfName())
        {
         CloseHalfPositions();
         ObjectSetInteger(0, HalfName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == AllName())
        {
         CloseAllPositions();
         ObjectSetInteger(0, AllName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == EvenName())
        {
         DoEven();
         ObjectSetInteger(0, EvenName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == RiskName())
        {
         CycleRisk();
         ObjectSetInteger(0, RiskName(), OBJPROP_STATE, false);
         UpdateUI();
         return;
        }
      if(sparam == CancelName())
        {
         CancelAllPending();
         ObjectSetInteger(0, CancelName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == ResetName())
        {
         ResetSL();
         ObjectSetInteger(0, ResetName(), OBJPROP_STATE, false);
         ChartRedraw(0);
         return;
        }
      if(sparam == EmaBtnName())
        {
         ToggleEmaMode();
         ObjectSetInteger(0, EmaBtnName(), OBJPROP_STATE, false);
         return;
        }
      if(sparam == UpName())
        {
         MoveSLOneBar(+1);
         ObjectSetInteger(0, UpName(), OBJPROP_STATE, false);
         return;
        }
      if(sparam == DownName())
        {
         MoveSLOneBar(-1);
         ObjectSetInteger(0, DownName(), OBJPROP_STATE, false);
         return;
        }
      if(sparam == AutoName())
        {
         g_autoBE = !g_autoBE;
         GlobalVariableSet(g_prefix + "autobe", g_autoBE ? 1.0 : 0.0);
         ObjectSetInteger(0, AutoName(), OBJPROP_STATE, false);
         UpdateUI();
         ChartRedraw(0);
         Print("[PATools] 自动推平保: ", g_autoBE ? "ON" : "OFF");
         return;
        }
      if(sparam == LockName())
        {
         g_slLocked = !g_slLocked;
         GlobalVariableSet(g_prefix + "sllock", g_slLocked ? 1.0 : 0.0);
         if(!g_slLocked) AutoFollowSL();     // 解锁后立刻归位一次
         ObjectSetInteger(0, LockName(), OBJPROP_STATE, false);
         LayoutUI();
         UpdateUI();
         ChartRedraw(0);
         Print("[PATools] 止损线跟随: ", g_slLocked ? "LOCK (已锁定)" : "UNLOCK (跟随中)");
         return;
        }
      return;
     }

   if(id == CHARTEVENT_OBJECT_DRAG)
     {
      if(sparam == SLName())
        {
         double p = ObjectGetDouble(0, SLName(), OBJPROP_PRICE, 0);
         if(p > 0.0)
           {
            g_slPrice = NormalizeDouble(p, _Digits);
            UpdateUI();
            LayoutUI();      // 按钮跟着线走
           }
        }
      return;
     }

   if(id == CHARTEVENT_CHART_CHANGE)
     {
      // 缩放/拖动/改尺寸: 重新布局与重绘 (200ms 节流)
      datetime now = (datetime)(GetTickCount() / 200);
      if(now == g_lastChartEvtMs) return;
      g_lastChartEvtMs = now;

      LayoutUI();
      RedrawAnnotations();
      UpdateUI();
      return;
     }
  }
