%%----------------------------------------------------
%%  公会战协议文件
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("trigger.hrl").

handle(24200, _Data, Role) ->
    guild_war_lib:info(Role),
    ok;

handle(24201, {Pos}, Role) ->
    guild_war_lib:def_info(Pos, Role),
    ok;

handle(24202, {Pos, Hp, Flag}, Role) ->
    case guild_war_lib:combat(Role, Pos, Hp, Flag) of
        {false, Msg, Count} ->
            {reply, {?false, Msg, Count}};
        {ok, Count} ->
            NRole = role_trigger:fire(#evt_guild_war{}, Role),
            {reply, {?true, <<>>, Count}, NRole}
    end;

handle(24204, {}, Role) ->
    guild_war_lib:get_war_info(Role),
    ok;

handle(24205, {}, _Role) ->
    {reply, {guild_war_mgr:get_match_info()}};

handle(24208, {}, #role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G} ->
            {reply, {G}};
        _ -> ok
    end;

handle(24209, {Gid, Sid, Pos}, _Role) ->
    {reply, guild_war_lib:get_pos_log_info({Gid, Sid}, Pos)};

%%handle(24210, {}, Role) ->
%%    case guild_war_lib:combat_npc(Role) of
%%        {false, Msg, Count} ->
%%            {reply, {?false, Msg, Count}};
%%        {ok, Count} ->
%%            {reply, {?true, <<>>, Count}}
%%    end;

handle(24212, {}, Role) ->
    {reply, {guild_war_lib:get_war_log(Role)}};

handle(24213, {}, Role) ->
    {reply, {guild_war_lib:get_cli_ranks(Role, 1000)}};

handle(24220, {}, Role) ->
    guild_war_lib:push_box_info(Role),
    ok;

%% 领取联盟战宝箱数据
handle(24221, {Order}, Role) ->
    case guild_war_lib:get_box_award(Role, Order) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
