%%----------------------------------------------------
%  聊天处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(say_limit_len               ,200).         %% 限制长度

%% 频道;1:世界;2:场景;4:帮派;8;队伍;16:传闻;32:顶部传闻;64:系统;128:顶部系统
-define(say_channel_world           ,1).            %% 世界
-define(say_channel_map             ,2).            %% 地图
-define(say_channel_guild           ,4).            %% 帮派
-define(say_channel_team            ,8).            %% 组队
-define(say_channel_rumor           ,16).           %% 传闻
-define(say_channel_rumor_top       ,32).           %% 传闻顶
-define(say_channel_rumor_left_top  ,48).           %% 传闻左下和顶
-define(say_channel_sys             ,64).           %% 系统
-define(say_channel_sys_top         ,128).          %% 系统顶
-define(say_channel_sys_left_top    ,192).          %% 系统左下和顶
-define(say_channel_sys_guild       ,256).          %% 系统帮派
-define(say_channel_sys_team        ,512).          %% 系统组队
-define(say_channel_cross           ,1024).         %% 跨服聊天
-define(say_channel_province        ,2048).         %% 同省聊天
-define(say_channel_private         ,999999999).    %% 私聊
-define(say_channel_subtitle        ,999999998).    %% 弹幕
-define(say_channel_room_bbs        ,999999997).    %% 个人空间留言板

-define(say_ext_type_guild_post, 1). %% 职位
-define(say_ext_type_arena, 2).      %% 竞技场段位
-define(say_ext_type_honor, 3).      %% 称号

-define(keyword_type_replace, 1).    %% 替换类型
-define(keyword_type_banned, 2).     %% 禁言类型
-define(keyword_type_interdict, 3).  %% 封号类型
-define(keyword_type_team_leader, 4).%% 是否队伍队长

%% 频道列表
-define(say_channel_list,
    [
        ?say_channel_world
        ,?say_channel_map
        ,?say_channel_guild
        ,?say_channel_team
        ,?say_channel_rumor
        ,?say_channel_rumor_top
        ,?say_channel_sys
        ,?say_channel_sys_top
        ,?say_channel_cross
        ,?say_channel_province
]).

%% sys_env存变量，用于禁止相关功能
%% sys_ban_rename  禁止修改角色名、公会名、公会公告、英雄评论开关  (true/false)
%% sys_ban_channel 禁止指定频道聊天，一个列表存禁止的频道ID  (list)

%% 聊天信息监控
-record(say_mon, {
            %% 角色ID
            rid = 0                     :: pos_integer(),
            %% 服务器标识
            srv_id = <<>>               :: binary(),
            %% 角色名称
            name = <<>>                 :: bitstring(),
            %% 发送时间
            ctime = 0                   :: non_neg_integer(),
            %% 等级
            lev = 0                     :: non_neg_integer(),
            %% VIP等级
            vip_lev = 0                 :: non_neg_integer(),
            %% 聊天内容
            msg = <<>>                  :: binary(),
            %% 备注
            remark = <<>>               :: binary()
         }
       ).

%% 离线信息
-record(say_send, {
     id = {0, <<>>}     %% 接收人ID
     ,name = <<>>       %% 发送者
     ,sex = 0           %% 发送者性别
     ,career = 0        %% 发送者职业
     ,lev = 0           %% 发送者等级
     ,face_id = 0       %% 发送者头像
     ,vip_lev = 0       %% 发送者VIP
     ,capacity = 0      %% 发送者标识
     ,head_bid = 0      %% 发送者头像框
     ,chat_bubble = 0   %% 发送者气泡
     ,msg_list = []     %% 发送者信息
     ,face_update_time = 0     %% 发送者自定义头像更新时间
     ,face_file = <<>>     %% 发送者自定义头像
}).

%% 发送者信息
-record(say_msg, {
    len = 0          %% 客户端自定义值
    ,msg = <<>>      %% 信息
    ,tick = 0        %% 时间
}).

%% 当前弹幕角色
-record(say_subtitle_role, {
    pid = 0          :: 0 | pid()
    ,conn_pid = 0    :: 0 | pid()
    ,type = 0        :: integer()
}).

%% 弹幕信息
-record(say_subtitle_msg, {
    id = 0              :: non_neg_integer()
    ,role_id = {0,<<>>}  :: {non_neg_integer(), bitstring()}
    ,name = <<>>        :: bitstring()
    ,msg = <<>>         :: bitstring()
    ,time = 0           :: non_neg_integer()
}).

%% 版本号
-define(m_say_ver, 1).                          % 角色聊天版本号
-define(say_frame_ver, 1).                      % 聊天框版本号

%% 角色聊天数据
-record(m_say, {
            %% 版本号
            ver = ?m_say_ver
            %% 当前聊天框
            , used = 0
            %% 聊天框列表[#say_frames{}]
            , frames = []
           }
       ).

%% 聊天框数据
-record(say_frame, {
            %% 版本号
            ver = ?say_frame_ver
            %% 基础Id
            , base_id = 0
            %% 过期时间
            , expire_time = 0
           }
       ).

%% 头像框配置数据
-record(say_frame_data, {
            %% 基础Id
            base_id = 0
            %% 名称
            , name = <<>>
            %% 组
            , group = 0
            %% 激活消耗
            , loss = []
            %% 是否面板激活
            , is_panel = 0
            %% 时效类型
            , expire_type = 0
            %% 过期时间
            , expire_time = 0
            %% 时效叠加类型
            , overlap = 0
            %% 属性
            , attr = []
           }
       ).

%% 发言历史记录（用于举报查看）
-record(say_history, {
    id = {0, <<>>}   %% 角色ID
    ,clear_time = 0  %% 用于定时清理记录，减轻存储压力
    ,lists = []
}).

%% 被举报记录
-record(violators_record, {
    id = {0, <<>>}
    ,name = <<>> %% 角色名
    ,lists = []  %% 今天举报的玩家ID
}).