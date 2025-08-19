%%----------------------------------------------------
%% 地图单位数据结构定义
%%
%% 所有放置到地图中的物件，统一称为"单位"，包括NPC、怪物、传送阵、陷井等
%% 单位有两种存在形式，固定和活动，固定的单位没有自主行为，但可以通过上层管理者通过改变单位的状态进行简单控制。活动的单位有自主行为，可以通过发送指令对其进行控制，比如发送进攻、防守、巡逻、移动等指令
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------

%% 怪物类
-define(unit_mon, 200).        %% 普通怪物
-define(unit_mon_boss, 201).   %% boss怪物
-define(unit_tele, 202).       %% 传送阵
-define(unit_evt, 203).        %% 神界事件

%% 单位辅助类型
-define(unit_minor_normal, 1). %% 普通
-define(unit_minor_adventure, 2). %% 神界冒险

%% 单位指令类型
-define(order_type_replace, 0). %% 替换
-define(order_type_before, 1).  %% 队列之前
-define(order_type_after, 2).   %% 队列之后

%% 单位特效 0,1,2,3 就不用了,以前已经用了
-define(unit_effect_status_standing, 4).   %% 回到站立动作
-define(unit_effect_status_atk_once, 5).   %% 攻击一下
-define(unit_effect_status_atk_loop, 6).   %% 循环攻击

%% 单位指令结构
-record(unit_order, {
        %% 指令
        order                   :: move | guard | attack | atom()
        %% 指令执行: 0-替换 1-现有指令之前 2-现有指令之后
        ,type = 0               :: 0..2
        %% 指令参数: 由指令决定，如果不合法跳过此指令
        ,arg                    :: undefined | tuple() | [tuple()]
        %% 指令缓存数据: 由指令决定，一般用于暂停或战斗结束后提取
        ,data                   :: undefined | term()
        %% 执行条件
        ,condition = []         :: list()
        %% 指令执行完之后操作
        ,over                   :: undefined | defense | stop | atom()
    }).

%% 单位基础数据
-record(unit_data, {
        %% 基础编号
        bid = auto                       :: auto | pos_integer()
        %% 类型
        ,type = ?unit_mon:: non_neg_integer()
        %% 辅助类型
        ,minor_type = ?unit_minor_normal         :: non_neg_integer()
        %% 名字
        ,name = ""                    :: bitstring()
        %% 是否活动的单位
        ,activity = 0                   :: 0..1
        %% 客房端直接创建
        ,cli_create = 0                 :: 0..1
        %% 指引级别 (0表示无引导)
        ,guide_lev = 0                  :: non_neg_integer()
        %% 状态(0:正常状态, 1:战斗中)
        ,status = 0                     :: non_neg_integer()
        %% 单位性质(0:中立 1:敌对 2:友善)
        ,nature = 0                     :: non_neg_integer()
        %% 是否禁用(空表示未禁止击杀，否则为禁止原因)
        ,disabled = <<>>              :: bitstring()
        %% 角色对该单位进行操作的条件需求
        ,condition = []                 :: [tuple()]
        %% 等级
        ,lev = 0                        :: non_neg_integer()
        %% 职业
        ,career = 0            :: non_neg_integer()
        %% 性别
        ,sex = 2                        :: non_neg_integer()
        %% 血量
        ,hp = 0                         :: non_neg_integer()
        %% 魔量
        ,mp = 0                         :: non_neg_integer()
        %% 血量上限
        ,hp_max = 0                     :: non_neg_integer()
        %% 魔量上限
        ,mp_max = 0                     :: non_neg_integer()
        %% 移动速度
        ,speed = 180                    :: pos_integer()
        %% 是否独占锁
        ,lock = 0                       :: 0 | 1
        %% 移动触发时间间隔
        ,t_move = 3                     :: pos_integer()
        %% 攻击触发的时间间隔
        ,t_atk = 3                      :: pos_integer()
        %% 单位触发追踪或守卫等指令的警戒距离
        ,range_trace = 200              :: pos_integer()
        %% 单位激活攻击指令的距离
        ,range_atk = 100                :: pos_integer()
        %% 技能ID列表
        ,gain = []                      :: list()
        %% 随从怪数据列表   [{UnitBaseId, 1个人打出现几率，每增加一个人时累加的出现几率}]
        ,slave = []                     :: list()
        %% 下几波怪 [第2波 :: [{UnitBaseId, Pos}, {UnitBaseId, Pos}], 第3波 :: [{UnitBaseId, Pos}], ...]
        ,waves = []                     :: list()
        %% 自由对白(特定情况下的对白由控制进程产生)
        ,talk = []                      :: list()
        %% 外观效果
        ,looks = []                     :: list()
        %% 指令集
        ,order = []                     :: list()
        %% 扩展数据(格式和意义由单位的类型决定)
        ,data = []                      :: list()
        %%                              {tele, {10001, 700, 900}} 传送阵
        %%                              {drop, {700, 900}} 坠落至同地图内某个点
        %%                              {jump, {700, 900}} 跳跃至同地图内某个点
        %%                              {fly, {700, 900}} 飞行至同地图某个点
        %% 在地图中所处的层次
        ,layer = 0                     :: non_neg_integer()
        %% 默认状态
        ,def_status = defense           :: defense | patrol | loaf
        %% 可用状态列表
        ,status_list = []               :: list()
        %% 掉落ID
        ,drop_id = 0               :: non_neg_integer()
        %% 活动掉落
        ,act_drops = []            :: list()
        ,tran_pos = []
        ,reward_panel_type = 1     %% 0 不弹奖励面板 1 弹奖励面板
        ,reward = []
        ,formation = {1, 1}        %% 阵法
        ,camp_type = 0             %% 阵营
    }
).

%% 单位
-record(unit, {
        %% 唯一编号
        id = {1, 1}                     :: {pos_integer(), pos_integer()}
        %% 类型
        ,type = ?unit_mon               :: non_neg_integer()
        %% 辅助类型
        ,minor_type = ?unit_minor_normal :: non_neg_integer()
        %% 进程ID(固定单位没有进程，该值为0)
        ,pid = 0                        :: non_neg_integer() | pid()
        %% 是否有进程
        ,activity = 0                   :: 0..1
        %% 战斗进程ID(单位没有战斗，该值为0)
        ,combat_pid = 0                 :: non_neg_integer() | pid()
        %% 名字
        ,name = ""                    :: bitstring()
        %% 状态(0:正常状态, 1:战斗中)
        ,status = 0                     :: non_neg_integer()
        %% 指引级别 (0表示无引导)
        ,guide_lev = 0                  :: non_neg_integer()
        %% 单位性质(0:中立 1:敌对 2:友善)
        ,nature = 0                     :: non_neg_integer()
        %% 品质
        ,quality = 0                    :: 0..4
        %% 在地图中所处的层次
        ,layer = 0                     :: non_neg_integer()
        %% 是否禁用(空表示未禁止击杀，否则为禁止原因)
        ,disabled = <<>>                :: bitstring()
        %% 基础ID
        ,base_id = 0                    :: non_neg_integer()
        %% 等级
        ,lev = 0                        :: non_neg_integer()
        %% 职业
        ,career = 0                    :: non_neg_integer()
        %% 性别
        ,sex = 0                        :: non_neg_integer()
        %% 血量
        ,hp = 0                         :: non_neg_integer()
        %% 血量上限
        ,hp_max = 0                     :: non_neg_integer()
        %% 移动速度
        ,speed = 1                      :: pos_integer()
        %% 是否独占锁
        ,lock = 0                       :: 0 | 1
        %% 默认状态
        ,def_status = defense           :: defense 
        %% 位置信息
        ,pos                            :: undefined | tuple()
        %% 外观效果
        ,looks = []                     :: [tuple()]
        %% 事件过滤列表
        ,evt = []                       :: [atom()]
        %% 进入某状态时的时间
        ,ts = {1, 1, 1}                 :: {pos_integer(), pos_integer(), pos_integer()}
        %% 超时时间
        ,timeout = 864000                    :: non_neg_integer()
        %% 巡逻时间间隔
        ,t_move = 1                     :: pos_integer()
        %% 追踪时间间隔
        ,t_atk = 1                      :: pos_integer()
        %% 扩展数据
        ,extra = []                 :: [tuple()]
                                    %% 用于保存扩展数据，不传给客户端
                                    %% 格式:{类型, 值, 值2, 字符串}
    }
).

%% 地图单位数据
-record(map_unit, {
        %% 编号
        id =  {1, 1}            :: {pos_integer(), pos_integer()}
        %% 类型
        ,type = ?unit_mon       :: pos_integer()
        %% 是否有进程
        ,activity = 0           :: 0..1
        %% 状态(0:正常状态, 1:战斗中)
        ,status = 0             :: non_neg_integer()
        %% 指引级别 (0表示无引导)
        ,guide_lev = 0          :: non_neg_integer()
        %% 名称
        ,name = ""            :: bitstring()
        %% 在地图中所处的层次
        ,layer = 0              :: non_neg_integer()
        %% 基础ID
        ,base_id = 0            :: non_neg_integer()
        %% 等级
        ,lev = 0                :: non_neg_integer()
        %% 职业
        ,career = 0            :: non_neg_integer()
        %% 性别
        ,sex = 0                :: non_neg_integer()
        %% 当前血量
        ,hp = 0                 :: non_neg_integer()
        %% 血量上限
        ,hp_max = 0             :: non_neg_integer()
        %% 移动速度
        ,speed = 1              :: pos_integer()
        %% 当前所在x坐标
        ,x = 0                  :: non_neg_integer()
        %% 当前所在y坐标
        ,y = 0                  :: non_neg_integer()
        %% 当前所在格子x坐标
        ,gx = 0                 :: non_neg_integer()
        %% 当前所在格子y坐标
        ,gy = 0                 :: non_neg_integer()
        %% 外观效果
        ,looks = []             :: [tuple()]
    }
).

%% 单位信息转换参数
-record(unit_make_args, {
            %% 位置
            pos = {0, 0, 0}
            %% 事件
            , evts = []
            %%
            , disabled = 0   :: 0|1
           }
       ).
