%% ---------------------------------------
%% @doc 游戏公共数据
%% @author cayleung
%% @end
%% ---------------------------------------
-module(game_lib).
-export([
      server_open_time/0, server_open_time/1     %% 获取开服时间
    , server_mrg_time/0, server_mrg_time/1     %% 获取合服时间
    , get_platform/0
    , get_server_id/0
    , pz_to_srvid/2
    , get_sid/0, get_sid/1
    , srv_id_to_platform/1
    , is_same_plat_group/2
    , is_same_plat_group/3
    , is_sy_channel/1

    , is_test/0
    , is_ios_verify/0
    , is_ios_verify/1
    , is_ios_platform/1
    , call_local_php/2
    , to_url_body_str/1
    , register_host/0
    , get_assets/2
    , oss_url/0
]).
-include("common.hrl").
-include("assets.hrl").

%% @spec server_open_time() -> int()
%% @doc 返回开服时间戳
server_open_time() -> server_open_time(ms).

%% @spec server_open_time(Flag) -> int()
%% Flag = atom() , ms | datetime | day | week
%% @doc 返回各种开服时间;时间戳|日期|天数|周数
%% day-天数-开服第N天,从1开始;({{2013,4,20},{14,0,0}}开服，到{{2013,4,21},{0,0,1}算2天)
%% week-周数-开服第N周,从1开始;({{2013,4,20},{14,0,0}}开服，到{{2013,4,26},{0,0,1}算2周)
server_open_time(ms) ->
    sys_env:get(open_timestamp);
server_open_time(zero) ->
    sys_env:get(open_timestamp_zero);
server_open_time(datetime) ->
    sys_env:get(open_datetime);
server_open_time(day) ->        %% 开服第N天,从1开始
    OpenTime = server_open_time(ms),
    max(1, (date:unixtime(zero) - date:unixtime({zero, OpenTime})) div ?day_s + 1);
server_open_time(merge_day) ->
    case sys_env:get(merge_timestamp) of
        MergeT when is_integer(MergeT) andalso MergeT > 0 ->
            max(1, (date:unixtime(zero) - date:unixtime({zero, MergeT})) div ?day_s + 1);
        _ -> -1
    end;
server_open_time(week) ->       %% 开服第N周,从1开始
    OpenTime = server_open_time(ms),
    max(1, ((date:unixtime(zero) - date:unixtime({zero, OpenTime})) div ?day_s) div 7 + 1);
server_open_time(native_week)->     %% 开服自然周，从1开始（比如上周六开服，这周二的时候已经是第二周了）
    {OpenDate, _}= server_open_time(datetime),
    {Y1, W1} = calendar:iso_week_number(OpenDate),
    {Y2, W2} = calendar:iso_week_number(),
    max(1, (Y2 - Y1) * 52 + (W2 - W1) + 1);
server_open_time(_Other) ->
    undefined.

%% 获取资产
get_assets(coin, #assets{coin = Val}) -> Val;
get_assets(gold, #assets{gold = Val}) -> Val;
get_assets(red_gold, #assets{red_gold = Val}) -> Val;
get_assets(arena_cent, #assets{arena_cent = Val}) -> Val;
get_assets(guild, #assets{guild = Val}) -> Val;
get_assets(hero_soul, #assets{hero_soul = Val}) -> Val;
get_assets(feat_point, #assets{feat_point = Val}) -> Val;
get_assets(friend_point, #assets{friend_point = Val}) -> Val;
get_assets(star_point, #assets{star_point = Val}) -> Val;
get_assets(sky_coin, #assets{sky_coin = Val}) -> Val;
get_assets(recruithigh_hero, #assets{recruithigh_hero = Val}) -> Val;
get_assets(expedition_medal, #assets{expedition_medal = Val}) -> Val;
get_assets(elite_coin, #assets{elite_coin = Val}) -> Val;
get_assets(_, _) -> 0.

%% 是否是诗悦渠道
-spec is_sy_channel(bitstring()) -> true | false.
is_sy_channel(<<"demo">>) -> true;
is_sy_channel(<<"release">>) -> true;
is_sy_channel(<<"10000">>) -> true;
is_sy_channel(Channel) when byte_size(Channel) =:= 4 -> true;
is_sy_channel(_) -> false.

%% 平台是否同组
is_same_plat_group(SysFlag, SrvId) ->
    is_same_plat_group(SysFlag, sys_lib:srv_id(), SrvId).
is_same_plat_group(SysFlag, SrvId1, SrvId2) ->
    cluster_data:get_group(SysFlag, SrvId1) =:= cluster_data:get_group(SysFlag, SrvId2).

%% @spec get_platform() -> list()
%% @doc  查询平台标记
get_platform() ->
    sys_env:get(platform).

%% @spec get_server_id() -> list()
%% @doc  查询区服id
get_server_id() ->
    sys_env:get(server_id).

%% @spec get_sid() -> int()
%% @doc 查询服务器序号（数字）
get_sid() ->
    L = string_util:explode(get_server_id(), "_"),
    ?l2i(lists:last(L)).

%% 获取注册服地址
register_host() ->
    register_host(get_platform()).
register_host("release2") -> "regset-sszg.shiyuegame.com";
register_host("sy") -> "regset-sszg.shiyuegame.com";
register_host("sygame") -> "regset-sszg.shiyuegame.com";
register_host("sygame2") -> "regset-sszg.shiyuegame.com";
register_host("symlf") -> "regset-sszg.shiyuegame.com";
register_host("iosmlf") -> "regset-sszg.shiyuegame.com";
register_host("mix") -> "regset-sszg.shiyuegame.com";
register_host("symix") -> "regset-sszg.shiyuegame.com";
register_host("symix2") -> "regset-sszg.shiyuegame.com";
register_host("9377") -> "regset-sszg.shiyuegame.com";
register_host("9377ios") -> "regset-sszg.shiyuegame.com";
register_host("tanwan") -> "regset-sszg.shiyuegame.com";
register_host("icebird") -> "regset-sszg.shiyuegame.com";
register_host(_) -> undefined.

%% 公共后台接口
oss_url() ->
    case sys_env:get(flume_host_group) of 
        1 -> "oss.api.shiyuegame.com";
        2 -> "oss.api.shiyuegame.com";
        10 -> "192.168.1.110";
        _ -> 
            case sys_env:get(platform) of 
                "local" -> "192.168.1.110";
                _ -> "local.oss.api.shiyuegame.com:23000"
            end
    end.

%% @spec get_sid(SrvId) -> int()
%% @doc 通过服务器id获取服务器序号
get_sid(SrvId) ->
    L = string_util:explode(SrvId, "_"),
    ?l2i(lists:last(L)).

%% @spec srv_id_to_platform(SrvId) ->  Platform
%% SrvId = binary()
%% Platform = string()
%% @doc 将服务器id转成平台标签
srv_id_to_platform(SrvId) ->
    case string_util:explode(?b2l(SrvId), "_") of
        [Platform|_] ->
            Platform;
        _ -> SrvId
    end.

pz_to_srvid(Plat, ZoneId) -> util:fbin(<<"~s_~w">>, [Plat, ZoneId]).

%% @spec server_mrg_time() -> undefined | int()
%% @doc 返回合服时间戳
server_mrg_time() ->
    case server_mrg_time(s) of
        0 -> undefined;
        MrgTime -> MrgTime
    end.

%% @spec server_mrg_time(Flag) -> int() | 0 undefined
%% Flag = atom() , s | datetime | day | week
%% @doc 返回各种合服时间;时间戳|日期|天数|周数
%% day-天数-合服第N天,从1开始;({{2013,4,20},{14,0,0}}合服，到{{2013,4,21},{0,0,1}算2天)
%% week-周数-合服第N周,从1开始;({{2013,4,20},{14,0,0}}合服，到{{2013,4,26},{0,0,1}算2周)
server_mrg_time(s) ->
    sys_env:get(merge_timestamp);
server_mrg_time(datetime) ->
    sys_env:get(merge_datetime);
server_mrg_time(day) ->        %% 合服第N天,从1开始
    case server_mrg_time(s) of
        0 -> undefined;
        MrgTime -> (date:unixtime(zero) - date:unixtime({zero, MrgTime})) div ?day_s + 1
    end;
server_mrg_time(week) ->       %% 合服第N周,从1开始
    case server_mrg_time(s) of
        0 -> undefined;
        MrgTime ->
            ((date:unixtime(zero) - date:unixtime({zero, MrgTime})) div ?day_s) div 7 + 1
    end;
%% 合服当天的0点
server_mrg_time({today, s}) ->
    date:unixtime({zero, server_mrg_time(s)});
server_mrg_time(_Other) ->
    undefined.

%% 判断是否是测试服!
is_test() ->
    case get_platform() of
        "uc" -> true;
        "test" -> true;
        _ -> false
    end.

%% 判断是否是IOS审核服
is_ios_verify() ->
    is_ios_verify(get_platform()).
is_ios_verify("verifyios") -> true;
is_ios_verify(<<"verifyios">>) -> true;
is_ios_verify(_) -> false.

%% 判断玩家是否属于IOS平台
is_ios_platform(<<"ewanios">>) -> true;
is_ios_platform(_Platform) ->
    case sys_env:get(platform) of
       "ewanios" -> true;
       _ -> false
   end.

%% 调用本地的PHP
%% call_local_php(Path, Arg) -> {ok, {_StatusLine, _Headers, _RtnBody}}|{error, Reason}
%% Host = Path = binary()
%% Reason = term
%% Arg=[{list()|binary(), list()|binary()}...]
call_local_php(Path, Arg) when is_list(Arg)->
    Body = to_url_body_str(Arg),
    call_local_php_1(Path, Body);
call_local_php(Path, Body) when is_binary(Body)->
call_local_php_1(Path, Body).

call_local_php_1(Path, Body) ->
    Host = sys_env:get(host),
    Url = binary_to_list(util:format("http://~s/~s", [Host, Path])),
%%     ?INFO("Url ~s", [Url]),
%%     ?INFO("Body ~s", [Body]),
    case catch httpc:request(post,
        {Url, [], "application/x-www-form-urlencoded", Body},
        [{timeout, 5000}], [])
    of
        {ok, {_StatusLine, _Headers, _RtnBody}} ->
%%                     ?INFO("~s", [_RtnBody]),
            {ok, {_StatusLine, _Headers, _RtnBody}};
        {error, _Reason} ->
            ?ERR("登陆接口提交异常~w", [_Reason]),
            {error, _Reason};
        Any ->
            ?ERR("登陆接口提交异常~w", [Any]),
            {error, bad_call}
    end.

to_url_body_str(List) -> to_url_body_str(lists:keysort(1, List), []).
to_url_body_str([], List) -> unicode:characters_to_binary(lists:reverse(List));
to_url_body_str([{Key, Val} | T], []) -> to_url_body_str(T, [[to_string(Key), "=", to_string(Val)]]);
to_url_body_str([{Key, Val} | T], L) -> to_url_body_str(T, [["&", to_string(Key), "=", to_string(Val)] | L]).

to_string(Val) when is_float(Val)-> float_to_list(Val, [{decimals, 2}, compact]);
to_string(Val) -> string_util:to_string(Val).
