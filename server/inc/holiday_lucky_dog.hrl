%%----------------------------------------------------
%% 幸运锦鲤活动
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(m_holiday_lucky_dog_ver, 1).        %% 幸运锦鲤活动版本号
-define(holiday_lucky_dog_info_ver, 1).     %% 幸运锦鲤活动版本号

%% 锦鲤角色信息
-record(m_holiday_lucky_dog, {
   ver = ?m_holiday_lucky_dog_ver
    ,camp_id = 0            %% 活动id
    ,info = []              %% 任务信息[{周期, [#holiday_lucky_dog_quest{}]}]
    ,ext = []               %% 杂项
}).

%% 礼包信息
-record(holiday_lucky_dog_quest, {
    quest_id = 0          %% 任务id
    ,val = 0               %% 任务进度值
    ,num = 0               %% 号码
    ,lucky_type = 0        %% 中奖情况(0:未开奖 1:金锦鲤  2:银锦鲤 3:铜锦鲤 4:幸运奖)
    ,finish = 0             %% 完成情况 (0:未完成 1:可领取 2:已领取)
    ,ext = []               %% 杂项
}).

%% 礼包信息
-record(holiday_lucky_dog_info, {
   ver = ?holiday_lucky_dog_info_ver
    ,camp_id = 0            %% 活动id
    ,period = 0             %% 进行中的周期
    ,status = 0             %% 进行中的状态(0:进行中 1:已开奖)
    ,lucky_dog = []         %% 锦鲤信息 {{周期，奖励类型}, maps}
    ,ext = []               %% 杂项
}).