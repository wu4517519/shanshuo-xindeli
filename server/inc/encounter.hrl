%%----------------------------------------------------
% 奇遇冒险
%% @author linguohui
%%----------------------------------------------------
%% 版本号
-define(ENCOUNTER_VER, 2).

-define(encounter_lev, encounter_data:get_const(encounter_lev)).                       %%等级限制
-define(encounter_update_time, encounter_data:get_const(encounter_update_time)).       %%刷新时间段

%% 奇遇冒险数据
-record(m_encounter, {
      %% 版本号
      ver = ?ENCOUNTER_VER                   ::pos_integer()
      %% 奇遇冒险唯一id
      ,id = 0                                ::pos_integer()
      %% 当前页数
      ,page = 0                              ::pos_integer()
      %% 上一次刷新时间戳
      ,update_time = 0                       ::pos_integer()
      %% 上一次奇遇冒险id
      ,last_id = 0                           ::pos_integer()
      %% 拥有过的奇遇冒险id
      ,had_list = []                         ::list()
      %% 下一次刷新必刷id
      ,must_id = 0                           ::pos_integer()
      %% 刷新时历史最大战力
      ,max_power = 0                         ::pos_integer()
      %% 选项
      ,choice = 0                            ::pos_integer()

}).

