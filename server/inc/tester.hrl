%%----------------------------------------------------
%% 测试器相关数据结构
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-ifdef(dbg_tester).
%% 输出调试信息
-define(T_DBG(Msg), logger:debug(Msg, [], ?MODULE, ?LINE)).
-define(T_DBG(F, A), logger:debug(F, A, ?MODULE, ?LINE)).
-else.
%% 停止输出调试信息
-define(T_DBG(Msg), ok).
-define(T_DBG(F, A), ok).
-endif.
-define(t_grid(V), V div 6).

-record(tester, {
        %% 角色ID
        id = {1, "", 1}       :: {pos_integer(), bitstring(), non_neg_integer()}
        %% 帐号名
        ,account = ""         :: bitstring()
        %% 平台标识
        ,platform = ""        :: bitstring()
        %% 区号
        ,zone_id = 1            :: pos_integer()
        %% SrvId
        ,srv_id = <<>>        :: bitstring()
        %% 角色名
        ,name = ""            :: bitstring()
        %% 域名
        ,host = ""            :: bitstring()
        %% 端口
        ,port = 8000            :: pos_integer()
        %% 性别
        ,sex = 0                :: 0..2
        %% 职业
        ,classes = 0            :: 0..4 
        %% 等级
        ,lev = 1                :: pos_integer()
        %% 所属阵营
        ,realm = 0              :: 0..2
        %% 当前血量
        ,hp = 1                 :: pos_integer()
        %% 当前法力
        ,mp = 1                 :: pos_integer()
        %% 血量最大值
        ,hp_max = 1             :: pos_integer()
        %% 法力最大值
        ,mp_max = 1             :: pos_integer()
        %% 批号
        ,n = 0                  :: non_neg_integer()
        %% 方式
        ,mod = quest            :: atom()
        %% 下一次登录编号增量
        ,next_add = 0           :: non_neg_integer()
        %% 最大编号值
        ,max_n = 6000000        :: pos_integer()
        %% 重启次数
        ,restart_num = 0        :: non_neg_integer()
        %% 最大重启次数
        ,restart_max = 0        :: non_neg_integer()
        %% 是否已登录
        ,is_login = 0           :: 0..1
        %% 连接方式
        ,client_type = 0        :: non_neg_integer()
        %% ai执行模式
        ,ai_mod = tester_ai_base :: atom()

        %% 进程ID
        ,pid = 0
        ,socket
        ,connect_time
        ,read_head = false      %% 标识正在读取数据包头

        ,map_id = 0             %% 当前地图ID
        ,line_id = 0            %% 线路
        ,x = 0                  %% 当前X坐标
        ,y = 0                  %% 当前Y坐标
        ,dir = 0                %% 方向

        ,quests = []            %% 当前正在进行的任务

        %% 物品
        ,p_bag = []             :: [tuple()]
        %% 装备
        ,p_eqm = []             :: [tuple()]
    }
).

%% 地图角色
-record(tester_map_obj, {
        id = {0, <<>>}   :: {non_neg_integer(), bitstring()}
        ,name = <<>>        :: bitstring()
        ,type = role     :: role | npc | mon | elem %% 类型
    }).
