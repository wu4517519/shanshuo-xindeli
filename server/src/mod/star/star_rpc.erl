%%----------------------------------------------------
%%  "星命系统协议"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("star.hrl").
-include("guild.hrl").

%%%% 获取星命系统数据
%%handle(11300, {}, #role{m_star = #m_star{star_list = StarList, fetter_list = FetterList}}) ->
%%    PushList = star_lib:to_cli(StarList),
%%    {reply, {PushList, FetterList}};
%%
%%%% 星命套装羁绊伙伴
%%handle(11302, {SetId, PosId, PartnerId}, Role) ->
%%    role:send_buff_begin(),
%%    case star:fetter(Role, SetId, PosId, PartnerId) of
%%        {false, Msg} ->
%%            role:send_buff_clean(),
%%            {reply, {?false, Msg, SetId, []}};
%%        {NRole, NewPos} ->
%%            role:send_buff_flush(),
%%            {reply, {?true, ?T("羁绊成功"), SetId, NewPos}, NRole}
%%    end;
%%
%%%% 星命套装取消羁绊伙伴
%%handle(11303, {SetId, PosId, PartnerId}, Role) ->
%%    case star:no_fetter(Role, SetId, PosId, PartnerId) of
%%        {false, Msg, NRole} ->
%%            {reply, {?false, Msg, SetId, []}, NRole};
%%        {NRole, NewPos} ->
%%            {reply, {?true, ?T("取消羁绊成功"), SetId, NewPos}, NRole}
%%    end;
%%
%%%% 穿戴命格
%%handle(11304, {SetId, ItemId}, Role) ->
%%    case star_natal:dress_natal(Role, SetId, ItemId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg}};
%%        {ok, NRole} ->
%%            {reply, {?true, ?T("穿戴成功")}, NRole}
%%    end;
%%
%%%%%% 卸下命格
%%%%handle(11305, {SetId, ItemId}, Role) ->
%%%%    case star_natal:drop_natal(Role, SetId, ItemId) of
%%%%        {false, Msg} ->
%%%%            {reply, {?false, Msg}};
%%%%        {ok, NRole} ->
%%%%            {reply, {?true, <<>>}, NRole}
%%%%    end;
%%
%%%% 命格升星
%%handle(11306, {ItemId, SetId}, Role) ->
%%    case star_natal:natal_star_up(Role, ItemId, SetId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, ItemId}};
%%        {ok, NRole} ->
%%            {reply, {?true, ?T("升星成功"), ItemId}, NRole}
%%    end;
%%
%%%% 星命解锁第二技能
%%handle(11307, {SetId}, Role) ->
%%    case star:open_fetter(Role, SetId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, []}};
%%        {ok, NRole, List} ->
%%            {reply, {?true, <<>>, List}, NRole}
%%    end;
%%
%%%% 命格升级
%%handle(11310, {SetId, ItemId}, Role) ->
%%    case star_natal:natal_lev_up(Role, SetId, ItemId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, SetId, ItemId, 0}};
%%        {ok, NRole, Lev} ->
%%            {reply, {?true, ?T("升级成功"), SetId, ItemId, Lev}, NRole}
%%    end;
%%
%%%% 命格突破
%%handle(11311, {SetId, ItemId}, Role) ->
%%    case star_natal:natal_break_up(Role, SetId, ItemId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, SetId, ItemId}};
%%        {ok, NRole} ->
%%            {reply, {?true, ?T("突破成功"), SetId, ItemId}, NRole}
%%    end;

%% 星命塔信息
handle(11320, {}, Role) ->
    case star_tower:info(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0, 0, []}};
        {Topwer, Count, BuyCount, List} ->
            {reply, {?true, <<>>, Topwer, Count, BuyCount, List}}
    end;

%% 星命塔购买挑战次数
handle(11321, {}, Role) ->
    case star_tower:buy_count(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}};
        {ok, NRole, Count, BuyCount} ->
            {reply, {?true, <<>>, Count, BuyCount}, NRole}
    end;

%% 挑战星命塔
handle(11322, {Tower}, Role) ->
    case star_tower:combat(Role, Tower) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 扫荡星命塔
handle(11324, {Tower}, Role) ->
    case star_tower:auto_combat(Role, Tower) of
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}};
        {ok, NRole, Count, BuyCount} ->
            {reply, {?true, <<>>, Count, BuyCount}, NRole}
    end;

%% 星命塔录像信息
handle(11325, {Tower}, _Role = #role{id = RoleId}) ->
    List = star_tower_mgr:get_relay_by_tower(Tower),
    {MyId, MyTime} =
    case star_tower_mgr:star_tower_role_replays(RoleId, Tower) of
        undefined -> {0, 0};
        Id -> Id
    end,
    {reply, {List, MyId, MyTime}};

%% 星命塔排行前三
handle(11327, {}, Role) ->
    case rank:check_rank_cond(Role) of
        ok ->
            List = star_tower:get_ranks(),
            {reply, {List}};
        _ ->
            ok
    end;

%% 领取首通奖励
handle(11328, {Id}, Role) ->
    case star_tower:get_awrad(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;



%%%% 请求占卜信息
%%handle(11330, {}, Role) ->
%%    Info = star_divination:get_info(Role),
%%    {reply, Info};
%%
%%%% 占卜
%%handle(11331, {Type, Count}, Role) ->
%%    case star_divination:divination(Role, Type, Count) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, 0, 0, 0, 0, [], []}};
%%        {ok, NRole, EndCount, Quality, DayCount, Flag, AwardList, AwardList2} ->
%%            {reply, {?true, <<>>, EndCount, Quality, DayCount, Flag, AwardList, AwardList2}, NRole}
%%    end;
%%
%%%% 运势刷新
%%handle(11332, {}, Role) ->
%%    case star_divination:ref(Role) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, 0, 0}};
%%        {ok, NRole, NewLuck, RefCount} ->
%%            {reply, {?true, ?T("运势刷新成功"), NewLuck, RefCount}, NRole}
%%    end;

%% 录像分享
handle(11333, {_ReplayId, 4, _Tower}, #role{guild_bag = #guild_bag{id = {0, <<>>}}}) ->
    {reply, {?true, ?T("加入公会才能分享到该频道")}};
handle(11333, {ReplayId, Channel, Tower}, Role) ->
    case combat_replay_mgr:get_replay(ReplayId) of
        none ->
            {reply, {?false, ?T("录像已过期")}};
        _ ->
            case role_misc:check_cd(star_tower_share, 10000) of
                true ->
                    star_tower:share(Role, {ReplayId, Channel, Tower}),
                    {reply, {?true, <<>>}};
                _ ->
                    {reply, {?false, ?T("分享过于频繁")}}
            end
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
