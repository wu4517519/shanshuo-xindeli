%%----------------------------------------------------
% 家园系统
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(M_HOME_VER, 3).    %% 角色家园版本号
-define(HOME_VER, 2).      %% 家园版本号
-define(HOME_UNIT_VER, 1). %% 家具版本号

-define(home_map, 60009).       %% 家园地图

%% 格子类型
-define(home_tile_type_land, 20).      %% 地板
-define(home_tile_type_l_wall, 21).    %% 左墙类型
-define(home_tile_type_r_wall, 22).    %% 右墙类型

%% 单位类型
-define(home_unit_type_land, 1).     %% 地面设备
-define(home_unit_type_wall, 2).     %% 墙壁设备
-define(home_unit_type_land_all, 3). %% 地板
-define(home_unit_type_wall_all, 4). %% 墙壁
-define(home_unit_type_carpet, 5).   %% 地毯

-define(home_unit_land_all_default, 200151).  %% 初始化地板
-define(home_unit_wall_all_default, 200152).  %% 初始化墙壁

%% 日志类型
-define(home_log_visit, 1).   %% 家园访问日志

%% 角色家园信息
-record(m_home, {
    ver = ?M_HOME_VER
    ,num = 0      %% 仓库的大小
    ,buy_num = 0  %% 购买的仓库大小
    ,list = []    %% 摆放的数据，在角色身上也存一份，损益的时候以这份为准
    ,day_visitors = []  %% 今日已访问的角色ID
    ,soft = 0        %% 舒适度
    ,max_soft = 0    %% 历史最大舒适度
    ,look_id = 0     %% 当前形象ID
    ,look_list = []  %% 已解锁形象列表
    ,last_visitors = {0, <<>>}  %% 上一个去访问的角色ID
    ,worship = 0             %% 点赞次数
    ,worship_list = []       %% 已点赞人数
    ,rand_list = []  %% 随机访问信息
    ,last_rand_time = 0  %% 随机刷新时间，不至于每次刷新都有变化
    ,set_list = []   %% 收集的套装
    ,last_hook_time = 0        %% 最后挂机时间
    ,acc_hook_time = 0         %% 累计挂机时间
    ,acc_hook_items = []       %% 累计挂机获得物品
    ,open_floor = []      %% 已开通的层数
    ,floor_list = []       %% 其他层的摆放数据，损益的时候以这份为准 {层数， 舒适度， 损益的东西}
    ,main_floor = 0        %% 主居室层数
    ,max_sum_soft = 0      %% 最大总舒适度
}).

%% 角色家园信息
-record(home, {
    ver = ?HOME_VER
    %% 角色ID
    ,id = {0, <<>>}
    %% 家园名
    ,name = <<>>
    %% 形象ID
    , look_id = 0
    %% 角色名
    ,bid = 0
    %% 墙体基本ID
    ,wall_bid = 0
    %% 地板基本ID
    ,land_bid = 0
    %% 舒适度
    ,soft = 0
    %% 家具 [#home_unit{}]
    ,home_unit = []
    %% 其他层的数据 [#home_floor{}]
    ,floor_list = []
    %% 记录（先废弃）
    ,log = []
    %% 当前已开放的层数
    ,open_floor = [1]
    %% 主居室层数
    ,main_floor = 1
}).

%% 家园扩层数据
-record(home_floor, {
    floor = 0
    % 墙体基本ID
    ,wall_bid = 0
    %% 地板基本ID
    ,land_bid = 0
    %% 舒适度
    ,soft = 0
    % 家具 [#home_unit{}]
    ,home_unit = []
}).

%% 家园额外信息
-record(home_ext, {
    %% 角色ID
    id = {0, <<>>}
    %% 来访的玩家数据
    ,visitors = []
    %% 记录
    ,log = []
}).

%% 家具设备单位
-record(home_unit, {
    ver = ?HOME_UNIT_VER
    %% 基础ID
    ,bid = 0         :: non_neg_integer()
    %% 位置索引
    ,index = 0       :: non_neg_integer()
    %% 方向
    ,dir = 1         :: 1..2
}).

%% 访客数据
-record(home_visitor, {
    id = {0, <<>>}   %% 角色ID
    ,name = <<>>     %% 访客姓名
    ,look_id = 0     %% 访客形象
    ,time = 0        %% 访问时间
    ,is_leave = 0    %% 是否已离开
}).

%% 日志
-record(home_log, {
    id = {0, <<>>}
    ,name = <<>>    %% 访客名字
    ,face = 0       %% 头像
    ,lev = 0        %% 等级
    ,is_friend = 0  %% 是否好友
    ,type = 0       %% 日志类型
    ,time = 0       %% 日志时间
    ,int_args = []      %% 整形参数
    ,str_args = []      %% 字符串参数

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 全跨服随机访问玩家
-record(home_rand_visit, {
    id = {0, <<>>}
    ,name = <<>>      %% 名字
    ,lev = 0          %% 等级
    ,sex = 0          %% 性别
    ,face = 0         %% 头像
    ,power = 0        %% 战力
    ,last_login = 0   %% 上次登陆时间
    ,soft = 0         %% 舒适度

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 套装奖励
-record(home_unit_set, {
    set_id = 0         %% 套装ID
    ,reward = []   %% 已领取的奖励
    ,collect = []  %% 已收集的BID
}).

%% 家园人气排行榜
-record(home_rank_rc, {
    id = {0, <<>>}              %% 角色id
    ,name = <<>>                %% 名字
    ,lev = 0                    %% 等级
    ,face = 0                   %% 头像
    ,avatar_bid = 0             %% 名字
    ,time = 0                   %% 时间
    ,cache_time = 0             %% 角色数据更新时间
    ,worship_num = 0            %% 点赞数量
    ,visit_num = 0              %% 访问数量
    ,soft = 0                   %% 舒适度
    ,score = 0                  %% 评分
    ,rank = 0                   %% 排名

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}
).

%% 角色人气排行
-record(home_role_rank, {
    id = {0, <<>>}              %% 角色id
    ,rank =  0                  %% 排名
}).

%% ----------------------- 配置数据 ----------------

-record(home_unit_data, {
    %% 单位设备ID
    bid = 0
    %% 名称
    ,name = <<>>
    %% 类型
    ,type = 0
    %% 默认方向
    ,dir = 1
    %% 套装ID
    ,set_id = 0
    %% 舒适度
    ,soft = 0
    %% 格子占用(方向为1时)
    ,tile_list_1 = []
    %% 格子占用(方向为2时)
    ,tile_list_2 = []
    %% 有效个数
    ,effect_count = 1
}).
