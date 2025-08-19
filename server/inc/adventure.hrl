%%----------------------------------------------------
%  冒险数据
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(adventure_ver, 10).      %% 版本号

%% 状态类型
-define(adventure_status_idle, 0).      %% 空闲
-define(adventure_status_cando, 1).     %% 可探索
-define(adventure_status_doing, 2).     %% 已探索
-define(adventure_status_finish, 3).    %% 通关

%% 操作类型
-define(adventure_action_show, 0).    %% 信息查看
-define(adventure_action_do, 1).      %% 操作处理
-define(adventure_action_ref, 2).     %% 刷新处理
-define(adventure_action_hook, 3).    %% 扫荡处理

-define(adventure_holiday_buff, 900903).  %% 活动加成BUFF

%% 角色冒险信息
-record(m_adventure, {
    ver = ?adventure_ver
    ,pass_id = 0            %% 通关层ID
    ,pass_num = 0           %% 通关数量
    ,explore_num = 0        %% 探索进度
    ,id = 0                 %% 当前所在层ID
    ,room = 0               %% 当前所在房间号
    ,first_room = 0         %% 起点房间
    ,boss_room = 0          %% BOSS房间
    ,room_list = []         %% 房间列表
    ,buff_list = []         %% buff列表信息 {BuffId, Num}
    ,shop_list = []         %% 商城商品
    ,start_time = 0         %% 开始时间
    ,end_time = 0           %% 结束时间
    ,plist = []             %% 掠夺伙伴信息{PId, HpPer, EndTime}
    ,is_kill_boss = 0       %% 是否击杀了boss
    ,init_time = 0          %% 本层开始时间
    ,skill_list = []        %% 技能列表信息
    ,bag_list = []          %% 本次获得道具信息
    ,map_id = 0             %% 地图ID
    ,partner_id = 0         %% 默认使用伙伴
    ,skill_used = []        %% 每轮使用次数
    ,round_reward = []      %% 每轮已领取宝箱
    ,round_evt_group = []   %% 每轮已出现事件组
    ,kill_mon = 0           %% 本轮已击杀守卫
    ,mine_combat_num = 0    %% 矿战可挑战次数
    ,mine_round_combat = 0  %% 本轮矿战进攻次数
    ,mine_round_reward = [] %% 本轮矿战领取宝箱
    ,current_id = 0         %% 当前层ID
    ,mine_buy_count = 0     %% 矿战购买次数

    ,init_id = 0            %% 本周期起始房间(保存每个周期起始的层数，用于判断是否加初始Buff)
    ,laste_num = 999        %% 上一轮以通关层数
}).

%% 房间信息
-record(a_room, {
    id = 1              %% 房间ID
    ,idx = 0            %% 探索编号
    ,evt_id = 0         %% 事件ID 
    ,res_id = 0         %% 资源ID 
    ,status = 0         %% 状态
    ,cond_status = 0    %% 条件状态
    ,lock = 0           %% 锁
    ,init_evt_id = 0    %% 初始事件
    ,ext = []           %% 附加信息
}).

%%--------------------- 配置数据 ----------------

-record(adventure_data, {
    id = 0          %% 层ID
    ,room = 0       %% 房间号
    ,name = <<>>    %% 名称 
    ,lose = []      %% 探索消耗
    %% ,evt_list = []  %% 事件信息
    %% ,type = 0       %% 类型
}).
