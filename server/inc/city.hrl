%%----------------------------------------------------
%  中心城
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-define(CITY_VER, 1).
-define(BUILDING_VER, 1).

%% 建筑ID
-define(BUILDING_TEMPLE,    1).    %% 神殿
-define(BUILDING_CHURCH,    2).    %% 教堂
-define(BUILDING_ALTAR,     3).    %% 祭坛
-define(BUILDING_WHARF,     4).    %% 码头
-define(BUILDING_EXCHANGE,  5).    %% 商会
-define(BUILDING_GUILD,     6).    %% 联盟
-define(BUILDING_ARENA,     7).    %% 竞技场
-define(BUILDING_ALCHEMY,   8).    %% 炼金场
-define(BUILDING_GOLD,      9).    %% 砖石场
-define(BUILDING_DUNGEON,      12).    %% 黑暗之门

%% 附加字段信息
-define(build_ext_make, 1).     %% 生产信息

%% 附加字段与客户端交互类型
-define(build_cli_ext_make_val, 1).   %% 生产当前量
-define(build_cli_ext_make_time, 2).  %% 生产结束时间

-define(build_cli_activate, 1).   %% 激活
-define(build_cli_uplev,    2).   %% 升级
-define(build_cli_get_make, 3).   %% 收取
-define(build_cli_other,   99).   %% 其它

%% 角色城市信息数据
-record(m_city, {
    ver = ?CITY_VER
    %% 建筑列表
    ,building = []    :: list()
}).

%% 建筑数据
-record(building, {
    %% 版本
    ver = ?BUILDING_VER
    %% ID
    ,id = 0         :: non_neg_integer()
    %% 等级
    ,lev = 0        :: non_neg_integer()
    %% 附加数据
    ,ext = []       :: list()
}).

%% 建筑基础数据
-record(building_data, {
    %% 建筑ID
    id = 0          :: non_neg_integer()
    %% 名称
    ,name = <<>>    :: bitstring()
    %% 激活条件
    ,activate = []  :: list()
    %% 是否可升级
    ,is_uplev = 0   :: 0..1
}).

%% 建筑等级数据
-record(building_lev_data, {
    %% 建筑ID
    id = 0          :: non_neg_integer()
    %% 名称
    ,name = <<>>    :: bitstring()
    %% 等级
    ,lev = 0        :: non_neg_integer()
    %% 升级消耗
    ,loss = []      :: list()
    %% 升级条件
    ,conds = []     :: list()
    %% 建筑效果
    ,effect = []    :: list()
    %% 生产资产
    ,make_assets    :: atom()
    %% 生产速度
    ,make_speed     :: undefined | tuple()
    %% 生产储存上限
    ,make_max = 0   :: non_neg_integer()
}).
