%%----------------------------------------------------
%  预言召唤-松果宝藏
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

-define(m_holiday_predict, 1).             %% 玩家松果宝藏活动数据版本号
-define(holiday_predict_type_1, 1).        %% 幸运松果
-define(holiday_predict_type_2, 2).        %% 豪华松果
-define(holiday_predict_buy_type_1, 1).        %% 松果币
-define(holiday_predict_buy_type_2, 2).        %% 钻石



%% 玩家活动数据
-record(m_holiday_predict, {
    %% 版本
    ver = ?m_holiday_predict           :: non_neg_integer()
    %% 当前活动ID
    ,camp_id = 0
    %% 松果宝藏数据 [#m_holiday_predict_info{}]
    ,info = []
}).

-record(holiday_predict_info, {
    %% 松果类型
    type = 0
    %% 总刷新次数
    ,count = 0
    %% 已购买的刷新N次必不出物品 [{物品id, 上次购买后刷新次数}|...]
    ,buy_list = []
    %% 当前松果物品[{位置，物品id}|...]
    ,rand_lists = []
    %% 是否购买
    ,flag = 0
}).

