%%----------------------------------------------------
%  个人空间
%% @author liufenglin
%%----------------------------------------------------

-define(ROLE_ROOM_VER, 3).  %% 角色个人信息版本
-define(ROLE_ROOM_FEAT_VER, 1).  %% 角色个人信息版本
-define(ROLE_ROOM_GROW_VER, 1).  %% 角色个人信息版本

-define(ROOM_FANS_DETS_NUM, 5).    %% 粉丝关系信息dets上限

%% 常量
-define(room_badges_all_pos, [1,2,3]). %% 荣誉徽章所有位置

%% 角色个人空间
-record(m_room, {
    ver = ?ROLE_ROOM_VER            %% 角色个人空间版本
    ,city_id = 0                    %% 账号
    ,fanse_list = []                %% 已关注列表 [role_id]
    ,honor_badges = []              %% 已激活的荣誉徽章
    ,honor_point = 0                %% 当前荣誉点数
    ,use_badges = []                %% 使用中的荣誉徽章 [{Pos, honor_badges_id}]

    ,room_bbs_set = 1               %% 留言板留言权限 (1:所有人可留言  2:仅好友可留言)
    ,room_bbs_num = 0               %% 留言板数量
}).

%% 角色个人空间成就
-record(m_room_feat, {
    ver = ?ROLE_ROOM_FEAT_VER                                       %% 角色个人空间版本
    ,flag = 0                                                       %% 是否需要兼容旧数据
    ,finish = []                :: [{pos_integer(), pos_integer()}] %% 已完成的成功(奖励已领取){Id, 领取时间}
    ,doing = []                 :: [tuple()]                        %% 进行中的成功[#quest{}]
    ,overdue = []               :: [pos_integer()]                  %% 过期未完成的
    ,ext = []                                                       %% 额外参数
}).

%% 角色个人空间成长之路
-record(m_room_grow, {
    ver = ?ROLE_ROOM_GROW_VER                                       %% 角色个人空间版本
    ,finish = []                :: [pos_integer()]                  %% 已完成的成功(奖励已领取)[Id]
    ,doing = []                 :: [tuple()]                        %% 进行中的成功[#quest{}]
    ,info = []                                                      %% 成长之路信息 []
    ,next_id = 1                                                    %% 下一条记录id
    ,ext = []                                                       %% 额外参数
}).

%% 角色个人空间成长记录
-record(room_grow, {
    id = 0                                                          %% 记录id
    ,order = 0                                                      %% 序号
    ,time = 0                                                       %% 完成时间
    ,arge = []                                                      %% 记录参数
    ,ext = []                                                       %% 额外参数
}).

%% 徽章信息
-record(room_honor_badges, {
    id = 0          %% 徽章id
    ,time = 0       %% 激活时间
}).

%% 留言板
-record(room_bbs_message, {
    id = {0, <<>>}          %% 角色id
    ,bbs_id = 0             %% 留言ID
    ,bbs_type = 0           %% 留言类型(1:留言   2:回复)
    ,reply_name = <<>>      %% 回复对象名(留言为<<>>)
    ,reply_bbs_id = 0       %% 回复的留言id(留言为0)
    ,reply_id = {0, <<>>}   %% 回复的角色id(留言为{0, <<>>})
    ,msg = <<>>             %% 回复/留言内容
    ,time = 0               %% 回复/留言时间

    ,tar_id = {0, <<>>}     %% 回复/留言角色id
    ,face_id = 0            %% 留言者头像id
    ,avatar_id = 0          %% 留言者头像框id
    ,lev = 0                %% 留言者等级
    ,sex = 0                %% 留言者性别
    ,name = 0               %% 名字

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 留言板灯泡提示数据
-record(room_bbs_message_below, {
    id = {0, <<>>}          %% 角色id
    ,role_id = {0, <<>>}    %% 留言板主人id
    ,name = <<>>            %% 灯泡提示的名字
    ,bbs_id = 0             %% 留言id
}).

%% 粉丝关系信息(粉丝出版需求没有关系的使用地方，暂时只存储关系信息，后续看需求增加 2019.5.27)
%% 只在玩家进程保存 谁关注了我
%% 我关注了谁，考虑到关注上限，只在#role{}存储
-record(room_fans, {
    myid = {0, <<>>}            %% 自己ID
    ,fid = {0, <<>>}            %% 关注自己的粉丝id
}
).

%% 本服粉丝数量
-record(room_fans_num, {
    id = {0, <<>>}            %% 自己ID
    ,fans = 0                 %% 粉丝数量
}
).

%% 粉丝关注排行榜
-record(room_rank_info, {
    id = {0, <<>>}              %% 角色id
    ,name = <<>>                %% 名字
    ,lev = 0                    %% 等级
    ,face = 0                   %% 头像
    ,avatar_bid = 0             %% 名字
    ,time = 0                   %% 时间
    ,fans_num = 0               %% 粉丝数量
    ,rank = 0                   %% 排名
    ,look_id = 0                %% 形象Id

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}
).