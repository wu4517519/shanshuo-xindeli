%%----------------------------------------------------
%% 圣物数据信息
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(M_HALIDOM_VER, 1).  %% 圣物数据版本信息
-define(HALIDOM_VER, 1).    %% 圣物版本

%% 角色圣物数据信息
-record(m_halidom, {
    ver = ?M_HALIDOM_VER
    ,list = []          %% 圣物信息列表
}).

-record(halidom, {
    ver = ?HALIDOM_VER
    ,id = 0         %% 圣物ID
    ,lev = 1        %% 圣物等级
    ,exp = 0        %% 等级经验
    ,lev_num = 0    %% 升级次数
    ,step = 0       %% 圣物阶数
    ,all_attr = []  %% 圣物总属性
}).
