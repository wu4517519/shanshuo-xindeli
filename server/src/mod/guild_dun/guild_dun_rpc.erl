%%----------------------------------------------------
% 公会副本RPC接口
%% @author liufenglin
%%----------------------------------------------------
-module(guild_dun_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("guild_dun.hrl").
-include("var.hrl").
-include("trigger.hrl").

%%handle(_, _, #role{guild_bag = #guild_bag{id = {0, <<>>}}}) ->
%%    ok;

%% 请求公会副本信息
handle(21300, {}, Role) ->
    guild_dun_lib:get_info(Role),
    ok;

%%%% 请求公会副本宝箱
%%handle(21303, {}, Role) ->
%%    List = guild_dun_lib:get_box_info(Role),
%%    {reply, {List}};
%%
%%%% 领取公会章节宝箱
%%handle(21304, {FId}, Role) ->
%%    case guild_dun_lib:get_box_award(Role, FId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, FId, 0}};
%%        {ok, NRole, Num} ->
%%            {reply, {?true, <<>>, FId, Num}, NRole}
%%    end;

%% 加buff
handle(21305, {}, Role) ->
    role:send_buff_begin(),
    case guild_dun_lib:add_buff(Role) of
        {ok, Role1, Msg} ->
            role:send_buff_flush(),
            NewRole = role_trigger:fire(#evt_guild_dun_buff{}, Role1),
            {reply, {?true, Msg}, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}}
    end;

%% 挑战公会副本
handle(21308, {BossId, FormationType, PosInfo, Hallows}, Role) ->
    case guild_dun_lib:combat_start(Role, BossId, FormationType, PosInfo, Hallows) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 请求购买挑战次数信息
handle(21311, {}, Role) ->
    case guild_dun_lib:buy_count_info(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, 0}};
        {ok, Count} ->
            {reply, {?true, <<>>, Count}}
    end;

%% 购买挑战次数
handle(21312, {Type}, Role) ->
    case guild_dun_lib:buy_count(Role) of
        {false, Msg, Count} ->
            {reply, {?false, Msg, Count, 0, Type}};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0, Type}};
        {ok, NewRole, Count, BuyCount} ->
            {reply, {?true, ?T("购买挑战次数成功！"), Count, BuyCount, Type}, NewRole}
    end;

%% 扫荡
handle(21317, {BossId}, Role) ->
    role:send_buff_begin(),
    case guild_dun_lib:auto_combat(Role, BossId) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg, 0, 0, 0, [], <<>>, []}};
        {ok, NewRole, DoCount, AllDps, BestPartnerId, AwardList, TargetName, PartnerDpsList} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, DoCount, AllDps, BestPartnerId, AwardList, TargetName, PartnerDpsList}, NewRole}
    end;

%% 请求公会伤害排行榜
handle(21318, {}, Role) ->
    {MyName, MyRank, MyMaxId, MyDayDps, OwnerId, OwnerName, FaceId, Lev, Power, AvatarBid, List} = guild_dun_lib:guild_dun_rank_guild(Role),
    PushList = lists:keysort(#guild_dun_rank_guild.rank, List),
    {reply, {MyName, MyRank, MyMaxId, MyDayDps, OwnerId, OwnerName, FaceId, Lev, Power, AvatarBid, PushList}};

%% 请求个人伤害排行榜
handle(21319, {BossId, StartNum, EndNum}, Role = #role{id = RoleId}) ->
    {MyRank, MyDps, List} = guild_dun_lib:guild_dun_rank_role(Role, BossId, StartNum, EndNum),
    MyWorship = var:get_role_var(RoleId, other, ?var_role_var_worship_guild_dun, 0),
    PushList = lists:keysort(#guild_dun_rank_role.rank, List),
    {Num, _} = var:get_var(Role, five, ?var_day_five_worship_guild_dun, {0, []}),
    CliL = [{R, var:get_role_var(TarRoleId, other, ?var_role_var_worship_guild_dun, 0), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_guild_dun)} || R = #guild_dun_rank_role{r_id = TarRoleId} <- PushList],
    {reply, {MyRank, MyDps, MyWorship, Num, CliL}};

%%%% 请求公会章节首通奖励
%%handle(21320, {}, Role) ->
%%    {reply, {guild_dun_lib:get_award_info(Role)}};
%%
%%%% 领取公会章节首通奖励
%%handle(21321, {FId}, Role) ->
%%    case guild_dun_lib:get_award(Role, FId) of
%%        {false, Msg} ->
%%            {reply, {FId, ?false, Msg}};
%%        {ok, NRole} ->
%%            {reply, {FId, ?true, ?T("领取成功")}, NRole}
%%    end;

%% 推送双倍时间开启
handle(21322, {}, Role) ->
    guild_dun_lib:push_is_double(Role),
    ok;

%% 集结
handle(21323, {}, Role) ->
    case guild_dun_lib:assemble(Role) of
        {false, Msg, AssembleTime} ->
            {reply, {?false, Msg, AssembleTime}};
        {ok, AssembleTime} ->
            {reply, {?true, ?T("发起成功"), AssembleTime}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
