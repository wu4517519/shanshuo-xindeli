%%----------------------------------------------------
%%  公会秘境
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_secret_area_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("var.hrl").
-include("guild_secret_area.hrl").

handle(_, _, #role{guild_bag = #guild_bag{id = {0, <<>>}}}) ->
    ok;

%% 公会秘境信息
handle(26800, {}, Role) ->
    guild_secret_area_lib:push(26800, Role),
    ok;

%% 讨伐Boss
handle(26801, {BossId}, Role) ->
    case role_misc:check_cd(rpc_26801, 1000) of
        true ->
            case guild_secret_area_lib:crusade(BossId, Role) of
                ok ->
                    {reply, {?true, <<>>}};
                {false, Reason} ->
                    {reply, {?false, Reason}};
                _ ->
                    {reply, {?false, ?T("讨伐失败")}}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁，请稍等几秒钟")}}
    end;

%%挑战公会秘境Boss
handle(26802, {BossId, FormationType, PosInfo, Hallows}, Role) ->
    case role_misc:check_cd(rpc_26802, 1000) of
        true ->
            case guild_secret_area_lib:combat_start(Role, BossId, FormationType, PosInfo, Hallows) of
                {ok, CombatType, NewRole} ->
                    {reply, {?true, <<>>, CombatType}, NewRole};
                {false, Reason} ->
                    {reply, {?false, Reason, 0}};
                _ ->
                    {reply, {?false, ?T("发起挑战失败"), 0}}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁，请稍等几秒钟"), 0}}
    end;

%%购买挑战次数
handle(26803, {BossId}, Role) ->
    role:send_buff_begin(),
    case guild_secret_area_lib:buy_time(Role, BossId) of
        {ok, NewRole, ResidueTime, ResidueBuyTime} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, ResidueTime, ResidueBuyTime}, NewRole};
        {false, Reason, ResidueTime, ResidueBuyTime} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, ResidueTime, ResidueBuyTime}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("购买次数失败"), 0, 0}}
    end;

%%领取阶段奖励
handle(26804, {BossId, Order}, Role) ->
    role:send_buff_begin(),
    case guild_secret_area_lib:get_progress_reward({BossId, Order}, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Order}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, Order}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("领取奖励失败"), Order}}
    end;

%%扫荡boss
handle(26805, {BossId}, Role) ->
    case role_misc:check_cd(rpc_26805, 2000) of
        true ->
            role:send_buff_begin(),
            case guild_secret_area_lib:mop(BossId, Role) of
                {ok, NewRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}, NewRole};
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason}};
                _ ->
                    role:send_buff_clean(),
                    {reply, {?false, ?T("扫荡失败")}}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁，请稍等几秒钟")}}
    end;

%%获得秘境Boss排行榜
handle(26806, {BossId, Flag}, #role{guild_bag = #guild_bag{id = GId}}) ->
    case guild_secret_area_rank:get_guild_secret_dps_list(GId, BossId) of
        DpsList when is_list(DpsList) ->
            case Flag of
                ?false ->
                    NewDpsList = lists:sublist(DpsList, 3),
                    {reply, {BossId, NewDpsList}};
                _ ->
                    {reply, {BossId, DpsList}}
            end;
        _ ->
            {reply, {BossId, []}}
    end;

%% 讨伐开始弹窗
handle(26807, {}, Role = #role{guild_bag = #guild_bag{id = Gid, pid = Pid}}) when is_pid(Pid) ->
    #guild_secret_area{number = Number, boss_detail = #boss_detail{count_time = CountTime, end_time = EndTime}} =  guild_secret_area_mgr:get_guild_secret(Gid),
    {OldGid, OldNumber, _Flag} = var:get_var(Role, other, ?var_other_guild_secret_push, {{0, <<>>}, 0, ?false}),
    case (Gid =/= OldGid orelse OldNumber =/= Number) andalso CountTime =:= 0 of
        true ->
            guild_secret_area_lib:push(26807, Role, {?false, EndTime});
        _ ->
            guild_secret_area_lib:push(26807, Role, {?true, EndTime})
    end,
    NewRole = var:set_var(Role, other, ?var_other_guild_secret_push, {Gid, Number, ?true}),
    {ok, NewRole};

%% 公会活跃度
handle(26810, {}, Role) ->
    guild_secret_area_lib:push(26810, Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
