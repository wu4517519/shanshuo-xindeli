%%----------------------------------------------------
%% 地图相关数据结构定义
%% @author yeahoo2000@gmail.com
%% 
%% * 地图与地图之间通过连接点相连，由地图编辑器中设置
%% * 连接点信息:{目标地图ID, X坐标, Y坐标, [条件列表]}
%% * 连接点可以被副本管理器等控制
%% * 角色进入地图有两种方式:1:访问连接点, 2:使用传送道具
%%----------------------------------------------------

-define(battle_id_normal, 0).
-define(battle_id_adventure, 1).

%% 网格大小定义
-define(GRID_WIDTH, 700).
-define(GRID_HEIGHT, 450).

-define(GX(X), util:floor(X / ?GRID_WIDTH)).  %% 将X坐标转换成gx
-define(GY(Y), util:floor(Y / ?GRID_HEIGHT)). %% 将X坐标转换成gy

-define(DX(X, W), if X =< 0 -> 0; X > W -> W; true -> X end). %% 将目标X坐标限定在有效范围
-define(DY(Y, H), if Y =< 0 -> 0; Y > H -> H; true -> Y end). %% 将目标Y坐标限定在有效范围

-define(TX(X,W), X div W).
-define(TY(Y,H), Y div H).

-define(map_type_normal, 0).      %% 普通场景
-define(map_type_dungeon, 1).     %% 副本场景

-define(map_team_follow_types, [?map_type_normal]).  %% 队伍跟随类型

-define(transmit_teleport, 1).     %% 瞬移
-define(map_guild_bid, 10001).     %% 副本BID

%% 地图在线信息
-record(map, {
        %% 地图ID
        id = 1              :: pos_integer()             
        %% 平台标识
        ,srv_id = ""    :: bitstring()
        %% 地图基础ID
        ,base_id = 1        :: pos_integer()
        %% 地图资源ID
        ,res_id = 0         :: non_neg_integer()
        %% 地图进程ID
        ,pid                :: undefined | pid()   
        %% 地图控制进程(处理地图上发生的事件) TODO:暂未使用
        ,ctrl_pid           :: undefined | pid()
        %% 网格信息
        ,grid_info = []     :: [{pid(), pos_integer()}]
        %% 地图名称
        ,name = ""        :: bitstring()
        %% 进入条件
        ,condition = []     :: list()
        %% 进入地图中的总人数
        ,num = 0            :: non_neg_integer()
        %% 每层中的允许最大人数 TODO:在正式上线时要改成正常的值
        ,max_pre_layer = 20  :: pos_integer()
        %% 宽度
        ,width = 1          :: pos_integer()
        %% 高度
        ,height = 1         :: pos_integer()
        %% 动态区域 [{Id,Val}]
        ,dynamic_block = [] :: list()
        %% 地图层检查标志
        ,layer_flag = 0     :: non_neg_integer()
    }
).

%% 地图网格状态数据
-record(map_grid, {
        %% 地图进程
        map_pid         :: undefined | pid()
        %% 地图ID
        ,map_id = 1     :: pos_integer()
        %% 地图BaseId
        ,base_id = 1    :: pos_integer()
        %% 地图宽度
        ,width = 1      :: pos_integer()
        %% 地图高度
        ,height = 1     :: pos_integer()
    }
).

%% 地图原始数据
-record(map_data, {
        %% 地图ID
        bid = 1             :: pos_integer()
        %% 地图类型        
        ,type = 0           :: non_neg_integer()
        %% 地图名称
        ,name = <<>>        :: bitstring()
        %% 默认进入点
        ,def_xy = {0, 0}    :: {pos_integer(), pos_integer()}
        %% 最小进入等级
        , min_lev = 0       :: non_neg_integer()
        %% %% 最大进入等级
        , max_lev = 9999    :: non_neg_integer()
        %% 进入地图的默认条件
        ,condition = []     :: [tuple()]
        %% [{X, Y} | ...] 复活点位置
        ,relive = []        :: [tuple()]
        %% 地图宽度
        ,width = 1          :: pos_integer()
        %% 地图长度
        ,height = 1         :: pos_integer()
        %% 单位格子X长度
        ,grid_x = 0         :: pos_integer()
        %% 单位格子Y长度
        ,grid_y = 0         :: pos_integer()
        %% 每层中的允许最大人数 TODO:在正式上线时要改成正常的值
        ,max_pre_layer = 60  :: pos_integer()
        %% 是否开机启动
        ,start_type = 0      :: 0..1
        %% 是否单人地图
        ,is_single = 0       :: 0..1
        %% 单位类型
        ,unit_list = []      :: [tuple()]
        %% 格子地貌
        ,tile_res_list=[]
    }
).
