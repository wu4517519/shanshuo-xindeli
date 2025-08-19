%%----------------------------------------------------
%  宠物出行
%% @author liufenglin
%%----------------------------------------------------

%% 版本号
-define(M_HOME_PET_VER, 6).                 % 宠物出行版本号

%% 常量
-define(home_pet_state_none, 0).        %% 宠物状态: 在家
-define(home_pet_state_home, 1).        %% 宠物状态: 在家
-define(home_pet_state_out, 2).         %% 宠物状态: 出行

%% 宠物事件
-define(home_pet_evt_out, 1).          %% 宠物事件: 出行
-define(home_pet_evt_home, 2).         %% 宠物事件: 回家

-define(home_pet_bag_hood, 1).          %% 宠物行囊: 食物
-define(home_pet_bag_item, 2).          %% 宠物状态: 道具
-define(home_pet_bag_next_hood, 3).     %% 宠物行囊: 下轮食物
-define(home_pet_bag_next_item, 4).     %% 宠物状态: 下轮道具

-record(m_home_pet, {
    ver = ?M_HOME_PET_VER   %% 版本号
    ,name = <<>>
    ,id = 0                 %% 宠物id
    ,rename_count = 0       %% 改名次数
    ,state = 0              %% 宠物状态(出行/在家/未激活)
    ,calc_time = 0          %% 下一次计算出行时间
    ,start_time = 0         %% 本次出行开始时间(在家为0)
    ,end_time = 0           %% 本次出行回家时间(在家为0)
    ,vigor = 0              %% 精力值
    ,vigor_time = 0         %% 精力下次回复时间
    ,set_item = []          %% 设置的道具[{type, item_id}]  1:食物 2:物品

    ,next_evt_id = 1        %% 下一个事件id
    ,city = 0               %% 出行城市id
    ,evt_list = []          %% 触发的所有事件 [{evt_id, time, evt_id，award}]
    ,do_evts = []           %% 客户端点击过的事件
    ,acc_evts = []          %% 累计需要推送给客户端的事件（客户端点击的时候移除）

    ,fire_time = 0          %% 宠物激活时间
    ,acc_out_time = 0       %% 累计出行时间
    ,acc_out_count = 0      %% 累计出行时间

    ,acc_items = []         %% 已激活的图鉴
    ,photos = []            %% 相册
    ,diarys = []            %% 日记

    ,day_talk = 0           %% 今日对话次数
    ,day_feed = 0           %% 今日喂食次数

    ,photos_next_id = 1     %% 下一个明信片id
    ,diarys_next_id = 1     %% 下一个日记id

    ,photos_had = []        %% 已激活过的相册
}).