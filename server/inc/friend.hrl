%%----------------------------------------------------
%  好友数据结构
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-define(M_FRIEND_VER, 1).
-define(role_friend_ver, 1).

-define(friend_min_lev, 5).        %% 好友最小等级
-define(friend_cross_min_lev, 5).  %% 跨服好友最小等级
-define(friend_present, 0).  %% 赠送体力
-define(friend_draw, 1).  %% 领取体力
-define(friend_present_count, 10).  %%每日赠送体力次数上限
-define(friend_draw_count, 30).  %% 每日领取体力次数总上限
-define(friend_draw_limit, 20).  %% 每日领取体力次数限制（之后领取只有金币）
-define(friend_present_val, 10).  %% 每次赠送友情点数量
-define(friend_present_coin_val, 10000).  %% 每次赠送金币数量

-define(friend_num_max, 100).   %% 好友数量上限

%% 角色好友信息
-record(m_friend, {
    ver = ?M_FRIEND_VER
    ,is_open = 0    %% 是否开通使用过好友系统 第一次增加好友时开通
    ,list = []      %% 好友列表信息 下线清空 不保存
}).

%% 角色身上好友数据
-record(friend_tmp, {
    fid = {0, <<>>}    %% 好友ID
   ,intimacy = 0       %% 亲密度
   ,ctime = 0          %% 加好友时间
   ,name = <<>>        %% 角色名称
   ,gname = <<>>       %% 公会名称
   ,gid = {0, <<>>}    %% 公会ID
   ,sex = 0            %% 性别
   ,career = 0         %% 职业
   ,face_id = 0        %% 头像ID
   ,avatar_bid = 0     %% 头像框
   ,lev = 0            %% 等级
   ,vip_lev = 0        %% VIP等级
   ,power = 0          %% 战力
   ,login_time = 0     %% 最后登录时间
   ,login_out_time = 0 %% 下线时间
   ,is_online = 0      %% 是否在线
   ,is_cross = 0       %% 是否跨服好友
   ,main_partner_id = 0%% 主伙伴id
   ,partner_bid = 0    %% 伙伴bid
   ,partner_lev = 0    %% 伙伴等级
   ,partner_star = 0   %% 伙伴星级
   ,is_awake = 0       %%"是否觉醒 1 觉醒 0 没有觉醒"}
   ,is_used =0            %%"今天是否已经使用了改好友的伙伴"}
   ,is_present = 0     %% 今天是否赠送体力(0:未赠送   1:已赠送)
   ,is_draw = 0        %% 是否可领取体力(0:不可领取    1:可领取)
   ,dun_id = 1         %% 组队副本当前阶段
   ,is_fanse = 0       %% 是否被关注
   ,is_home = 0        %% 是否开通了家园
   ,soft = 0           %% 家园舒适度
   ,face_update_time = 0 %% 自定义头像更新时间
   ,face_file = <<>>     %% 自定义头像
}).

%% 好友关系信息
-record(friend, {
     myid = 0            %% 自己ID
     ,fid = {0, <<>>}    %% 好友ID
     ,intimacy = 0       %% 亲密度
     ,is_draw = 0        %% 是否可领取体力(0:不可领取    1:可领取)
     ,ctime = 0          %% 加好友时间
   }
).

%% 角色好友信息
-record(role_friend, {
     id = {0, <<>>}      %% 好友ID
     ,name = <<>>        %% 角色名称
     ,gname = <<>>       %% 公会名称
     ,gid = {0, <<>>}    %% 公会ID
     ,sex = 0            %% 性别
     ,career = 0         %% 职业
     ,face_id = 0        %% 头像ID
     ,lev = 0            %% 等级
     ,power = 0          %% 战力
     ,login_time = 0     %% 最后登录时间
     ,login_out_time = 0 %% 下线时间
     ,is_online = 0      %% 是否在线
     ,main_partner_id = 0%% 主伙伴id
     ,partner_bid = 0    %% 伙伴bid
     ,partner_lev = 0    %% 伙伴等级
     ,partner_star = 0   %% 伙伴星级
     ,is_home = 0       %%"是否开启家园"}
     ,avatar_bid = 0     %% 头像框
     ,vip_lev = 0        %% VIP等级
     ,dun_id = 1         %% 组队副本当前阶段
     ,soft = 0           %% 家园舒适度
     ,face_update_time = 0 %% 自定义头像更新时间
     ,face_file = <<>>     %% 自定义头像
   }
).

%% 请求增加好友信息
-record(friend_req, {
     id = {0, <<>>}      %% 好友ID
     ,name = <<>>        %% 角色名称
     ,sex = 0            %% 性别
     ,career = 0         %% 职业
     ,face_id = 0        %% 头像ID
     ,lev = 0            %% 等级
     ,power = 0          %% 战力
     ,time = 0           %% 时间
     ,avatar_bid = 0     %% 头像框
     ,face_update_time = 0 %% 自定义头像更新时间
     ,face_file = <<>>     %% 自定义头像
}).
