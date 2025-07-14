%%----------------------------------------------------
% 资产相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(assets).
-export([
    login/1
    ,ready/1
    ,zero_flush/2
    ,add_day_val/4
]).
-include("common.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("game_assets.hrl").
-include("city.hrl").
-include("timer.hrl").
-include("log.hrl").
-include("var.hrl").
-include("vip.hrl").

%% 资产数值每天监控信息
-define(assets_day_montior_list, [
    {?assets_coin, 350000000}
    ,{?assets_gold, 150000}
    %% ,{?assets_silver_coin, 12000000}
    %% ,{?assets_energy, 100000}
    ,{?assets_guild, 500000}
    ,{?assets_arena_cent, 50000}
    ,{?assets_hero_soul, 500000}
    ,{?assets_boss_point, 5000}
    ,{?assets_star_point, 50000}
    ,{?assets_arena_guesscent, 20000}
]).

%% @doc 角色登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{assets = Assets}) ->
%%    {ok, Role#role{assets = Assets#assets{}}}.
    Role2 = Role#role{assets = Assets#assets{}},
    NewRole = do_mail_holiday_assets(Role2),
    {ok, NewRole}.

do_mail_holiday_assets(Role = #role{holiday_assets = HolidayAssets}) ->
    MailIds = [80301, 80302, 80303, 80304],
    case lists:sum([Val || {Id, Val} <- HolidayAssets, lists:member(Id, MailIds)]) of
        Num when Num > 0 ->
            {Assets, Items} = format:split_assets_items([{?assets_coin, Num * 10000}]),
            {ok, NRole} = mail:add(Role, {?T("年兽活动字符返还邮件"), ?T("亲爱的冒险者大人，以下是您在年兽活动中未使用的字符所转换的金币，以1比1万金币转换，请注意查收"), Assets, Items, ?LS("年兽活动字符返还邮件"), ?day_s(7) + date:unixtime()}),
            NewHolidayAssets = [{Id2, Val2} || {Id2, Val2} <- HolidayAssets, not lists:member(Id2, MailIds)],
            NewRole = NRole#role{holiday_assets = NewHolidayAssets},
            ?INFO("[~ts]年兽活动字符返还：~w", [Role#role.name, [{Id, Val} || {Id, Val} <- HolidayAssets, lists:member(Id, MailIds)]]),
            NewRole;
        _ ->
            Role
    end.

%% @doc 准备
ready(Role) ->
    {ok, Role}.

%% @doc 0点更新
-spec zero_flush(#role{}, #role{}) -> ok | {ok, #role{}}.
zero_flush(Role = #role{lev = Lev}, OldRole) ->
    case Lev >= 10 of
        true -> assets_montior(?assets_day_montior_list, OldRole);
        _ -> pass 
    end,
    {ok, Role}.

assets_montior([], _Role) ->
    ok;
assets_montior([{Type, DayMax} | T], Role = #role{id = {Rid, SrvId}, lev = Lev, m_vip = #m_vip{lev = VipLev}}) ->
    DayVal = var:get_list_val(Role, day, ?var_day_assets, Type),
    case DayVal > DayMax of
        true ->
            ?ERR("assets_montior_by_mail角色[~w:~s:~ts][lev:~w,vip:~w]资产数值[~w]出现异常:~w > ~w", [Rid, SrvId, Role#role.name, Lev, VipLev, Type, DayVal, DayMax]);
        _ -> 
            assets_montior(T, Role)
    end.

%% @doc 增加每天资产值 
-spec add_day_val(#role{}, Flag::atom(), pos_integer(), pos_integer()) -> #role{}.
add_day_val(Role, convert, _Type, _Val) -> 
    Role;
add_day_val(Role, _Flag, Type, Val) ->
    var:add_list_val(Role, day, ?var_day_assets, Type, Val).
