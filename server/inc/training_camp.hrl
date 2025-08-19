%%----------------------------------------------------
% 新手训练营相关
%% @author linguohui
%%----------------------------------------------------
%% 版本号
-define(TRAINING_CAMP_VER, 2).

-define(training_camp_lev_limit, training_camp_data:get_const(training_camp_lev_limit)). %%开启条件


%% 新手训练营数据结构
-record(m_training_camp, {
      %% 版本号
      ver = ?TRAINING_CAMP_VER                  ::pos_integer()
      %% 已通关id
      ,finish_id = []                           ::list()
      %% 已经进入过界面的Id
      ,first_id = []                            ::list()
      %%已经点击过阵法图标的id
      ,formation_id = []                        ::list()
}).



