%%----------------------------------------------------
%  联盟数据结构
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(GUILD_VER, 7).    %% 联盟版本号
-define(GUILD_MEM_VER, 6). %% 联盟成员版本号
-define(GUILD_BAG_VER, 2). %% 联盟背包版本号

%% 未加入联盟时的联盟Id
-define(guild_null_id, {0, <<>>}).

-define(guild_min_lev, guild_data:get_const(guild_min_lev)). %% 联盟最小要求

-define(guild_post_leader, 1).       %% 会长
-define(guild_post_vice_leader, 2).  %% 副会长
-define(guild_post_normal, 3).       %% 普通成员

-define(guild_quit_time_out, guild_data:get_const(guild_quit_cd)). %% 退帮再入帮时间
-define(guild_leader_create_guild_cd, guild_data:get_const(guild_leader_create_guild_cd)). %% 会长退会再建会CD(小时)
-define(guild_mem_create_guild_cd, guild_data:get_const(guild_mem_create_guild_cd)). %% 会员退会再建会CD(小时)

-define(guild_apply_auto, 0).       %% 自动入帮
-define(guild_apply_need_agree, 1). %% 需要同意
-define(guild_apply_close, 2).      %% 不能申请入帮

-define(guild_dun_combat_ap, 1).    %% 使用法攻輸出的boss类型
-define(guild_dun_combat_ad, 2).    %% 使用物攻輸出的boss类型

-define(guild_red_packet_type_coin, 1).  %% 金币红包
-define(guild_red_packet_type_gold, 2).  %% 钻石红包
-define(guild_red_packet_type_exp, 3).   %% 经验红包

-define(guild_red_packet_log_num, 50).    %% 发送红包／接收红包最大日志记录
-define(guild_red_packet_timeout, 86400). %% 红包超时时间

-define(guild_war_log, 1).    %% 公会战日志
-define(guild_donate_log, 2).    %% 公会捐献日志
-define(guild_dun_log, 3).    %% 公会副本日志
-define(guild_oth_log, 4).    %% 公会其他日志

%% 公会天变量
-define(g_day_var_kick, 1).      %% 踢人数量
-define(g_day_var_kick_gold, 2). %% 钻石捐款踢人数量

%% 公会日志信息
-record(guild_log, {
    key = {0, <<>>}               %% 键 (公会id)
    ,list = []                    %% 日志列表
}).


%% 日志数据信息
-record(guild_log_info, {
    id = 0                  %% 日志ID
    ,guild_id = {0, <<>>}   %% 公会ID
    ,type = 0               %% 日志类型
    ,time = 0               %% 时间
    ,role_id = {0, <<>>}    %% 角色ID
    ,role_name = 0          %% 角色名
    ,msg = <<>>             %% 信息
}).

%% 联盟背包
-record(guild_bag, {
    ver = ?GUILD_BAG_VER
    ,id = {0, <<>>}   %% 联盟ID
    ,pid              %% 联盟PID
    ,name = <<>>      %% 联盟名
    ,post = 0         %% 职位
    ,lev = 0          %% 联盟等级
    ,join_time = 0    %% 入帮时间
    ,quit_time = 0    %% 上次退联盟时间
    ,send_time = 0    %% 上次发红包时间
    ,send_num = 0     %% 发送红包数量
    ,recv_num = 0     %% 领取红包数量
    ,true_quit_time = 0     %% 上次退联盟时间的真实时间（用于创建公会）
    ,quit_post = 0     %% 上次退联盟时职位：0会员 1会长（用于创建公会）

}).

%% 联盟数据
-record(guild, {
    ver = ?GUILD_VER
    ,id = {0, <<>>}         %% 联盟ID
    ,name = <<>>            %% 联盟名
    ,lev = 1                %% 联盟等级
    ,exp = 0                %% 经验
    ,day_exp = 0            %% 天经验
    ,pid = 0                %% 联盟PID
    ,leader_name = <<>>     %% 帮主名称
    ,leader_id = {0, <<>>}  %% 帮主ID
    ,members = []           %% 联盟成员列表
    ,members_num = 1        %% 联盟成员人数
    ,members_max = 50       %% 联盟成员最大人数
    ,next_id = 1            %% 唯一ID生成器
    ,sign = <<>>            %% 联盟签名
    ,apply_lev = ?guild_min_lev %% 申请需要等级
    ,apply_type = 1         %% 申请类型
    ,recruit_num = 0        %% 今天招募次数
    ,cache                  %% 存级数据 不参与持久化
    ,sync = 0               %% 同步次数
    ,create_time = 0        %% 建帮时间
    ,power = 0              %% 联盟总战力
    ,rename_time = 0        %% 联盟改名时间
    ,lock_time = 0          %% 锁定时间
    ,donate_exp = 0         %% 捐献获得的联盟经验
    ,red_packet = []        %% 红包情况
    ,guild_war_box_end_time = 0 %% 联盟战胜利宝箱结束时间
    ,guild_war_relust = 0   %% 联盟战胜利宝箱状态(0:失败宝箱， 1:胜利宝箱)
    ,guild_war_box = []     %% 联盟战胜利宝箱 [#guild_war_box{}]
    ,guild_war_sign = []    %% 联盟战参与人员[role_id()]
    ,day_var = []           %% 天变量信息
    ,vice_leader_mail = 0   %% 副会长弹劾邮件是否已发送
    ,normal_mail = 0        %% 成员弹劾邮件是否已发送
    ,vitality = 0           %% 活跃度
    ,apply_power = 0        %% 申请需要战力
}).

%% 联盟缓存
-record(guild_cache, {
}).

%% 联盟战宝箱
-record(guild_war_box, {
    order = 0               %% 序号
    ,rid = 0                %% 开启者id
    ,sid = <<>>                %% 开启者sid
    ,name = <<>>               %% 开启者name
    ,item_id = 0            %% 道具id
    ,item_num = 0           %% 道具数量
}).

%% 联盟成员数据
-record(guild_member, {
    ver = ?GUILD_MEM_VER
    ,id = {0, <<>>}         %% 成员ID
    ,pid = 0                %% 角色PID
    ,name = <<>>            %% 成员名
    ,face = 0               %% 头像
    ,lev = 0                %% 成员等级
    ,sex = 1                %% 性别
    ,power = 0              %% 战力
    ,post = 0               %% 职位
    ,vip_lev = 0            %% VIP等级
    ,online = 1             %% 在线状态
    ,join_time = 0          %% 加入时间
    ,login_time = 0         %% 最后在线时间
    ,donate = 0             %% 贡献
    ,day_donate = 0         %% 今天贡献
    ,avatar_bid = 0         %% 头像框
    ,red_packet_num = 0     %% 累计发红包数量
    ,red_packet_price = 0   %% 累计发红包价值
    ,red_packet_time = 0    %% 最后发放红包时间
    ,red_packet_recv_num = 0    %% 领红包次数
    ,red_packet_recv_time = 0  %% 领红包时间
    ,active_lev = 0            %% 活跃等级
    ,day_donate_type = 0    %% 今天贡献类型
    ,day_donate_time = 0    %% 今天贡献时间
    ,day_dun_time = 0       %% 公会副本剩余购买次数
    ,day_war_time = 0       %% 公会战剩余挑战次数
    ,look_id = 0            %% 形象Id
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 联盟成员申请数据
-record(guild_apply, {
    gid = {0, <<>>}    %% 联盟ID
    ,id = {0, <<>>}    %% 成员ID
    ,pid = 0           %% 角色PID
    ,name = <<>>       %% 成员名
    ,face = 0          %% 成员头像
    ,lev = 0           %% 成员等级
    ,power = 0         %% 战力
    ,post = 0          %% 职位
    ,vip_lev = 0       %% VIP等级
    ,online = 1        %% 在线状态
    ,apply_time = 0    %% 加入时间
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 联盟数据
-record(guild_rank, {
    id = {0, <<>>}         %% 联盟ID
    ,name = <<>>            %% 联盟名
    ,lev = 1                %% 联盟等级
    ,exp = 0
    ,leader_name = <<>>     %% 帮主名称
    ,leader_id = {0, <<>>}  %% 帮主ID
    ,leader_face = 0        %% 帮主头像
    ,leader_lev = 0         %% 帮主等级
    ,members_num = 1        %% 联盟成员人数
    ,members_max = 50       %% 联盟成员最大人数
    ,apply_lev = 0          %% 申请需要等级
    ,apply_type = 1         %% 申请类型
    ,create_time = 0        %% 建帮时间
    ,power = 0              %% 联盟总战力
    ,index = 0              %% 排名
    ,leader_avatar_bid = 0  %% 头像框基础id
    ,leader_look_id = 0     %% 帮主形象id
    ,leader_face_update_time = 0 %% 自定义头像更新时间
    ,leader_face_file = <<>>     %% 自定义头像
    ,apply_power = 0          %% 申请需要战力
}).

%% 联盟合并
-record(g_merge, {
    gid = {0, <<>>}     %% 发起方联盟ID
    ,gname = <<>>       %% 发起方联盟名
    ,gid2 = {0, <<>>}   %% 对方联盟ID
    ,gname2 = <<>>      %% 对方联盟名
    ,role_id = {0, <<>>}%% 发起方角色ID
    ,rname = <<>>       %% 发起方角色名
    ,end_time = 0       %% 过期时间
    ,gold = 0           %% 消耗钻石
}).

%% ----配置数据---------

%% 权限职位信息
-record(guild_position, {
    id = 0         %% 职位ID
    ,name = <<>>   %% 职位名
    ,limit = []    %% 权限
}).

%% 联盟等级数据
-record(guild_data, {
    lev = 0          %% 等级
    ,exp = 0         %% 升级经验
    ,num = 0         %% 人数
    ,maintain = 0    %% 维护消耗
}).

%% 联盟成员红包
-record(g_mem_red_packet, {
    id = {{0, <<>>}, 0}          %% {联盟ID, 红包序号}
    ,rid = {0, <<>>}             %% 发送角色ID
    ,name = <<>>                 %% 发送角色名
    ,face_id = 0                 %% 发送角色头像
    ,avatar_bid = 0              %% 发送角色头像框
    ,post = <<>>                 %% 发送角色职位
    ,type = 0                    %% 红包类型
    ,num = 0                     %% 已领人数
    ,max_num = 0                 %% 最大人数
    ,val = 0                     %% 已领额度
    ,max_val = 0                 %% 最大额度
    ,list = []                   %% 红包列表
    ,mems = []                   %% 领取人信息 {RoleId, RName, Val, Time}
    ,start_time = 0              %% 开始时间
    ,end_time = 0                %% 超时时间
    ,msg_id = 0                  %% 红包寄语ID
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).
