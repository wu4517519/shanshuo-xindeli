%%----------------------------------------------------
% 礼包相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(GIFT_RAND_TYPE_BACK, 1).       %% 取随机道具时，放回随机
-define(GIFT_RAND_TYPE_NOT_BACK, 0).   %% 取随机道具时，不放回随机

%% 礼包基础数据
-record(gift_data, {
    id = 0                  %% 礼包ID
    ,name = <<>>            %% 名称
    ,loss = []              %% 开启需要扣除
    ,items = []             %% 固定产出道具
    ,notice_items = []      %% 需要公千道具
    ,max_open = 0           %% 最大开启次数
    ,day_open = 0           %% 最天最大开启次数
    ,rand_num = 0           %% 随机道具数量
    ,rand_type = ?GIFT_RAND_TYPE_NOT_BACK
    ,priority_rand_gifts = []    %% 优先随机这个地方
    ,stat_num = 0           %% 需要统计次数
}).

%% 随机礼包数据
-record(gift_rand_data, {
    id = 0                  %% 礼包ID
    ,name = <<>>            %% 名称
    ,bid = 0                %% 产出物品ID
    ,num = 1                %% 产出物品数量
    ,bind = 1               %% 是否绑定物品
    ,sex = 2                %% 性别要求
    ,career = 0             %% 职业要求
    ,rand = 0               %% 权重
    ,min_lev = 0            %% 最小等级要求
    ,max_lev = 0            %% 最大等级要求
    ,can_out = 0            %% 前X次必不出
    ,can_out2 = 0           %% 开出后X次内必不出
    ,must_out = 0           %% 必出次数
    ,max_out = 0            %% 最大出现次数
    ,rand_list = []         %% 概率列表
}).

%% 自选礼包数据
-record(gift_chose_data, {
    id = 0                  %% 礼包ID
    ,name = <<>>            %% 名称
    ,bid = 0                %% 产出物品ID
    ,num = 1                %% 产出物品数量
    ,bind = 1               %% 是否绑定物品
    ,sex = 2                %% 性别要求
    ,career = 0             %% 职业要求
    ,min_lev = 0            %% 最小等级要求
    ,max_lev = 0            %% 最大等级要求
    ,auto_open = 0          %% 是否自动开启
    ,sort_id = 1          %% 排序ID
}).
