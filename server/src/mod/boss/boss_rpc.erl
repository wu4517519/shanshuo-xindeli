%%----------------------------------------------------
%%  BOSS_RPC
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(boss_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("boss.hrl").

%% 获取个人BOSS信息
handle(20500, {}, Role) ->
    boss:push_boss(Role),
    ok;

%% 挑战个人BOSS
handle(20501, {BossId}, Role) ->
    case boss:combat(Role, BossId) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 扫荡个人BOSS
handle(20502, {BossId}, Role) ->
    case boss:auto(Role, BossId) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%%----------- 世界BOSS

%% 世界BOSS个人信息
handle(20530, {}, Role) ->
    world_boss:push(Role),
    ok;

%% 购买挑战次数
handle(20531, {}, Role) ->
    case world_boss:buy_num(Role) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, ?T("购买成功")}, NRole}
    end;

%% 挑战世界BOSS
handle(20532, {BossId}, Role) ->
    case world_boss:combat(Role, BossId) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 刷新BOSS
handle(20533, {BossId}, Role) ->
    role:send_buff_begin(),
    case world_boss:ref_boss(Role, BossId) of 
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, ?T("刷新成功")}, NRole}
    end;


%% 获取世界BOSS信息
handle(20535, {}, Role) ->
    world_boss:push_boss(Role),
    ok;

%% 获取BOSS伤害排行榜
handle(20537, {BossId}, _Role) when BossId > 0 ->
    {ok, RankList} = world_boss_mgr:boss_rank(BossId),
    {reply, {BossId, RankList}};

%% 获取BOSS击杀日志
handle(20538, {BossId}, _Role) when BossId > 0 ->
    {ok, #world_boss{kill_log = LogList}} = world_boss_mgr:get_boss(BossId),
    {reply, {BossId, LogList}};

%% 获取提醒BOSS信息
handle(20540, {}, #role{m_boss = #m_boss{world_remind = WorldRemind}}) ->
    {reply, {WorldRemind}};

%% 设置提醒BOSS信息
handle(20541, {WorldRemind0}, Role = #role{m_boss = MBoss}) ->
    WorldRemind = [BossId || BossId <- WorldRemind0, boss_data:get_world_boss(BossId) =/= undefined],
    {ok, Role#role{m_boss = MBoss#m_boss{world_remind = WorldRemind}}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
