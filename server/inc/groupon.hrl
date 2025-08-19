%%----------------------------------------------------
%  钻石团购活动
%% @author 刘锋林
%%----------------------------------------------------


%% 玩家活动数据
-record(groupon_data, {
    %% id  {RoleId, 活动基础id, 礼包id}
    id = {{0, <<>>}, 0, 0}     :: non_neg_integer()
    %% 购买时价格
    ,price = 0
}).

%% 全服购买数据
-record(groupon_all_num, {
    %% id  {活动基础id, 礼包id}
    id = {0, 0}     :: non_neg_integer()
    %% 当前购买人数
    ,num = 0
    %% 当前折扣
    ,discount = 10
    %% 当前价格
    ,price = 0
}).
