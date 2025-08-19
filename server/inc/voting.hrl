%%----------------------------------------------------
% VIP相关
%% @author linguohui
%%----------------------------------------------------
%% 版本号
-define(VOTING_VER, 1).                         %%投票结构版本号
-define(VOTING_DETAIL_VER, 1).                  %%具体投票情况版本号

-define(VOTING_VOTE, 1).                        %%投票期间
-define(VOTING_BOARD, 2).                       %%公告期间
-define(VOTING_NO, 3).                          %%无投票

-define(vote_point, merge_voting_data:get_const(vote_point)).   %%投票基础点
-define(level_limit, merge_voting_data:get_const(level_limit)).   %%玩家等级达70级可参与投票
-define(role_time_limit, merge_voting_data:get_const(role_time_limit)).   %%玩家创号时长达7天可参与投票

%%具体投票情况
-record(voting_detail, {
    %%版本号
    ver = ?VOTING_DETAIL_VER                     ::pos_integer()
    %% 投票唯一id
    ,id = 0                                      ::pos_integer()
    %%投票情况 {id, vip, flag}
    ,role_voting = []                            ::list()
}).

%% 投票数据结构
-record(voting, {
    %% 版本号
    ver = ?VOTING_VER                           ::pos_integer()
    %%唯一标识 平台和区号
    ,platform_zone = {<<>>, 0}                  ::tuple()
    %% 当前投票唯一id
    ,id = 0                                     ::pos_integer()
    %% 开始时间
    ,start_time = 0                             ::pos_integer()
    %% 结束时间
    ,end_time = 0                               ::pos_integer()
    %% 公告时间
    ,board_time = 0                             ::pos_integer()
    %%本轮投票是否发过邮件结果
    ,is_email = ?false                          ::pos_integer()
    %% 以往进行过的投票id
    ,finish_id = []                             ::list()
    %%投票情况 #voting_detail{}
    ,voting_list = []                           ::list()
}).

