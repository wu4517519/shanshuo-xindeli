%%----------------------------------------------------
%% @doc 关键字过滤
%% @author cayleung@gmail.com
%% @end
%%----------------------------------------------------
-module(keyword).
-behaviour(gen_server).
-export(
    [
        reload/0
        ,reload_ad/0
        ,filter/1 
        ,filter/2          %% 关键字过滤
        ,check/2             %% 是否包含关键字
        ,is_ad/2
        ,ad_type/1
        ,filter_return_keyword/1
    ]
).
-export([start_link/0, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include("common.hrl").
-include("say.hrl").
-define(keyword_index, keyword_index).
-define(keyword_index2, keyword_index2).
-define(keyword_index3, keyword_index3).
-define(keyword_index_ad, keyword_index_ad).
-define(keyword_index_word, keyword_index_word).

-define(index_type_include, 1).  %% 包含有
-define(index_type_over, 2).     %% 包含有 并且再加词也不会再有了
-define(index_type_continue, 3). %% 包含有当前一段
-record(state, {}).

%% @doc 重载
reload() -> ?MODULE ! reload.

%% @doc 重载
reload_ad() -> ?MODULE ! reload_ad.

%% @doc 关键字过滤
-spec filter(bitstring()) -> bitstring().
filter(Msg) ->
    filter(base, Msg).

%% @doc 关键字过滤
-spec filter(atom(), bitstring()) -> bitstring().
filter(Flag, Str) when is_list(Str) -> filter(Flag, list_to_binary(Str));
filter(base, Bin) -> element(1, do_filter_tab([?keyword_index, ?keyword_index3, ?keyword_index_word], Bin, []));
filter(Flag, _Bin) ->
    ?ERR("错误类型~w", [Flag]),
    <<>>.

%% @doc 关键字过滤并且返回相应的关键字
-spec filter_return_keyword(Msg::bitstring()) -> {bitstring(), list()}.
filter_return_keyword(Msg) ->
    do_filter_tab([?keyword_index, ?keyword_index3, ?keyword_index_word], Msg, []).

do_filter_tab([], Bin, Keywords) ->
    {Bin, Keywords};
do_filter_tab([Tab = ?keyword_index_word | T], Bin, Keywords) ->
    case do_filter(Bin, <<>>, Tab, []) of 
        {NewBin, NewKeywords = [_, _ | _]} -> %% 中2个以上才算
            do_filter_tab(T, NewBin, NewKeywords ++ Keywords);
        _->
            do_filter_tab(T, Bin, Keywords)
    end;
do_filter_tab([Tab | T], Bin, Keywords) ->
    {NewBin, NewKeywords} = do_filter(Bin, <<>>, Tab, Keywords),
    do_filter_tab(T, NewBin, NewKeywords).
do_filter(<<>>, Body, _Tab, Keywords) -> {Body, Keywords};
do_filter(Bin, Body, Tab, Keywords) ->
    case do_filter_f1(<<>>, Bin, Tab, [], Keywords) of
        {true, Rest, NewKeywords} -> do_filter(Rest, <<Body/binary, "*">>, Tab, NewKeywords);    %% 被过滤了
        false ->
            {Word, Rest} = get_word(Bin),   %% 抛弃一个字
            do_filter(Rest, <<Body/binary, Word/binary>>, Tab, Keywords)      %% 无过滤
    end.

do_filter_f1(_Words, <<>>, _Tab, [], _) -> false;
do_filter_f1(_Words, <<>>, _Tab, [Buff|_], KeyWords) -> {true, Buff, KeyWords};
do_filter_f1(Words, Rest, Tab, Buffs, KeyWords) ->
    {Word, Rest2} = get_word(Rest),
    Words2 = <<Words/binary, (to_up(Word))/binary>>,
    case get_index(Tab, Words2) of
        ?index_type_continue -> %% 继续关键字
            do_filter_f1(Words2, Rest2, Tab, Buffs, KeyWords);
        ?index_type_over -> {true, Rest2, [Words2 | KeyWords]};   %% 关键词结束
        ?index_type_include ->  %% 子关键字
            do_filter_f1(Words2, Rest2, Tab, [Rest2|Buffs], [Words2 | KeyWords]);
        _ ->        %% 断开了
            do_filter_f1(<<>>, <<>>, Tab, Buffs, KeyWords)
    end.

%% @doc 字符合法性检测
-spec check(atom(), bitstring()) -> true|false.
check(Flag, Str) when is_list(Str) -> 
    check(Flag, list_to_binary(Str));
check(base, Bin) ->
    do_check_tab([?keyword_index, ?keyword_index2, ?keyword_index3, ?keyword_index_ad], Bin) =:= true;
check(name, Bin) ->
    case do_check_name(Bin) of
        false -> false;
        true ->
            do_check_tab([?keyword_index, ?keyword_index2, ?keyword_index3, ?keyword_index_ad], Bin) =:= true
    end;
check(Flag, _Bin) ->
    ?ERR("错误类型~w", [Flag]),
    false.

%% 检查角字
do_check_name(Bin) when is_binary(Bin) ->
    do_check_name(?b2l(Bin));
do_check_name(Str) ->
    %% 貌似测试只有bitstring才能正确执行到结果
    %% unicode字符集：
    %% {FF00}-{FFEF} 通用ASCII全角标点符号集
    %% {3000}-{303F} 中日韩标点符号集
    %% {4E00}-{9FBF} 中日韩统一汉字
    case re:run(?l2b(Str), "([毛习胡刁X进近今禁斤尽大主胖守夶平评坪萍呯玶泙岼屏大席胖政吴帮邦国过瘟搵揾韫家嘉假伽茄寳甲假庆青林琳礼李理磕克墙强彭媛].*){2,}|([\\d零壹贰叁肆伍陆柒捌玖一二三四五六七八九oO〇lIi丨Qq扣抠秋叩啾群裙].*){5}|[^a-zA-Z0-9\\x{4E00}-\\x{9FA5}_D\351\\256\\261\\x{394}\\x{3A8}\\x{3A9}\\x{3C9}\722\\x{418}\\x{424}\\x{E3F}\\x{2030}\\x{2033}\\x{203B}\\x{20AF}\\x{2105}\\x{2109}\\x{2121}\\x{2122}\\x{2190}\\x{2191}\\x{2192}\\x{2193}\\x{2196}\\x{2197}\\x{2198}\\x{2199}\\x{2208}\\x{220F}\\x{2211}\\x{221A}\\x{221E}\\x{2228}\\x{2229}\\x{222A}\\x{224C}\\x{2260}\\x{2261}\\x{2264}\\x{2265}\\x{2299}\\x{22A5}\\x{2312}\\x{2566}\\x{2606}\\x{2661}\\x{266A}\\x{3001}\\x{3003}\\x{3005}\\x{3007}\\x{3024}\\x{3028}\\x{304C}\\x{3065}\\x{306C}\\x{3074}\\x{3077}\\x{307D}\\x{307E}\\x{309E}\\x{30AF}\\x{30BA}\\x{30D1}\\x{30D7}\\x{30DA}\\x{30DF}\\x{30FE}\\x{FE4C}\\x{FFE0}\\x{FFE1}\\x{306E}\\x{2116}\\x{706c}\\x{4e36}\\x{4e28}\\x{4e3f}\\x{2573}\\x{256c}\\x{5350}\\x{2103}\\x{0021}]", [{capture, none}, caseless, unicode]) of
        match -> false; %%<<"角色名只允许使用汉字、字母、数字和下划线">>}; %% 含有非法字符 
        nomatch -> true
    end.
%%     case re:run(?l2b(Str), "[\x{3000}\x{3010}]", [{capture, none}, caseless, unicode]) of%% 过滤掉【　这两个特殊符号
%%       match -> false;
%%       _-> do_check_name_f1(Str)
%%     end.
%% 
%% do_check_name_f1([]) -> true;
%% do_check_name_f1([C|T]) 
%% when (C >= $0 andalso C =< $9) 
%% orelse (C >= $a andalso C =< $z) 
%% orelse (C >= $A andalso C =< $Z)  
%% orelse C == $_
%% -> do_check_name_f1(T);
%% do_check_name_f1([C|_]) when C =< 127 -> false;
%% do_check_name_f1([_C|T]) -> do_check_name_f1(T).

%% @hidden
do_check_tab([], _Bin) -> true;
do_check_tab([Tab | T], Bin) -> 
    case do_check(Bin, Tab, <<>>) of 
        true -> do_check_tab(T, Bin);
        Ret -> Ret 
    end.
do_check(<<>>, _Tab, _Buff) -> true;
do_check(Bin, Tab, Buff) ->
    {Word, Rest} = get_word_ad(Bin),
    Word1 = to_up(Word),
    NewBuff = <<Buff/binary, Word1/binary>>,
    case get_index(Tab, NewBuff) of
    _ when NewBuff == <<>> -> do_check(Rest, Tab, NewBuff);        %% 空标示会有问题，所以忽略
    ?index_type_continue -> do_check(Rest, Tab, NewBuff);        %% 部分关键字
    ?index_type_over -> {false, NewBuff}; 
    ?index_type_include -> {false, NewBuff};
    _ ->
        case byte_size(Buff) of
        0 -> do_check(Rest, Tab, <<>>);           %% 首字符
        _ -> %% 非首字符，丢弃buff再查一下当前字符
            {_Word, BuffRest} = get_word_ad(Buff),
            %% ?DEBUG("===~ts == ~ts", [Buff, BuffRest]),
            do_check(<<BuffRest/binary, Bin/binary>>, Tab, <<>>) %% 丢弃一个字符 重新开始

            %% case get_index(Tab, Word1) of
            %% ?index_type_continue -> do_check(Rest, Tab, Word1);%% 部分关键字
            %% ?index_type_over -> {false, Word1}; 
            %% ?index_type_include -> {false, Word1};
            %% _ -> do_check(Rest, Tab, <<>>)   %% 没问题
            %% end
        end
    end.

%% 转换成大写
to_up(<<H:8>>) when H >= $a andalso H =< $z -> <<(H-32)>>;
to_up(W) -> W.

%% 头键词初始化
word_init(<<>>, _Tab, _Head) -> ok;
word_init(Bin, Tab, Head) ->
    case get_word_ad(Bin) of
    {Word, <<>>} ->
        Head2 = <<Head/binary, (to_up(Word))/binary>>,
        case get_index(Tab, Head2) of
        ?index_type_continue -> set_index(Tab, Head2, ?index_type_include);
        ?index_type_over -> ok;
        ?index_type_include -> ok;
        _ -> set_index(Tab, Head2, ?index_type_over)
        end;
    {Word, Rest} ->
        Head2 = <<Head/binary, (to_up(Word))/binary>>,
        case get_index(Tab, Head2) of
        ?index_type_include -> %% 正常不会来这里
            word_init(Rest, Tab, Head2);
        ?index_type_over ->             %% 有短关键字
            set_index(Tab, Head2, ?index_type_include),
            word_init(Rest, Tab, Head2);          %%
        ?index_type_continue ->         %% 有自身关键字，但未结束
            word_init(Rest, Tab, Head2);
        _ ->
            set_index(Tab, Head2, ?index_type_continue),
            word_init(Rest, Tab, Head2)
        end
    end.

%% hidden
get_index(?keyword_index_word, Key) -> 
    get_index_word(Key);
get_index(Tab, Key) ->
    case ets:lookup(Tab, Key) of
    [{_, Flag}] -> Flag;
    [] -> undefined
    end.
set_index(Tab, Key, Flag) ->
    ets:insert(Tab, {Key, Flag}).

get_index_word(<<"毛"/utf8>>) -> ?index_type_over;
get_index_word(<<"习"/utf8>>) -> ?index_type_over;
get_index_word(<<"胡"/utf8>>) -> ?index_type_over;
get_index_word(<<"袭"/utf8>>) -> ?index_type_over;
get_index_word(<<"刁"/utf8>>) -> ?index_type_over;
get_index_word(<<"X "/utf8>>) -> ?index_type_over;
get_index_word(<<"进"/utf8>>) -> ?index_type_over;
get_index_word(<<"近"/utf8>>) -> ?index_type_over;
get_index_word(<<"今"/utf8>>) -> ?index_type_over;
get_index_word(<<"禁"/utf8>>) -> ?index_type_over;
get_index_word(<<"斤"/utf8>>) -> ?index_type_over;
get_index_word(<<"尽"/utf8>>) -> ?index_type_over;
get_index_word(<<"大"/utf8>>) -> ?index_type_over;
get_index_word(<<"主"/utf8>>) -> ?index_type_over;
get_index_word(<<"胖"/utf8>>) -> ?index_type_over;
get_index_word(<<"守"/utf8>>) -> ?index_type_over;
get_index_word(<<"夶"/utf8>>) -> ?index_type_over;
get_index_word(<<"平"/utf8>>) -> ?index_type_over;
get_index_word(<<"评"/utf8>>) -> ?index_type_over;
get_index_word(<<"坪"/utf8>>) -> ?index_type_over;
get_index_word(<<"萍"/utf8>>) -> ?index_type_over;
get_index_word(<<"呯"/utf8>>) -> ?index_type_over;
get_index_word(<<"玶"/utf8>>) -> ?index_type_over;
get_index_word(<<"泙"/utf8>>) -> ?index_type_over;
get_index_word(<<"岼"/utf8>>) -> ?index_type_over;
get_index_word(<<"屏"/utf8>>) -> ?index_type_over;
get_index_word(<<"大"/utf8>>) -> ?index_type_over;
get_index_word(<<"席"/utf8>>) -> ?index_type_over;
get_index_word(<<"胖"/utf8>>) -> ?index_type_over;
get_index_word(<<"政"/utf8>>) -> ?index_type_over;
get_index_word(<<"吴"/utf8>>) -> ?index_type_over;
get_index_word(<<"帮"/utf8>>) -> ?index_type_over;
get_index_word(<<"邦"/utf8>>) -> ?index_type_over;
get_index_word(<<"国"/utf8>>) -> ?index_type_over;
get_index_word(<<"过"/utf8>>) -> ?index_type_over;
get_index_word(<<"瘟"/utf8>>) -> ?index_type_over;
get_index_word(<<"搵"/utf8>>) -> ?index_type_over;
get_index_word(<<"揾"/utf8>>) -> ?index_type_over;
get_index_word(<<"韫"/utf8>>) -> ?index_type_over;
get_index_word(<<"家"/utf8>>) -> ?index_type_over;
get_index_word(<<"嘉"/utf8>>) -> ?index_type_over;
get_index_word(<<"假"/utf8>>) -> ?index_type_over;
get_index_word(<<"伽"/utf8>>) -> ?index_type_over;
get_index_word(<<"茄"/utf8>>) -> ?index_type_over;
get_index_word(<<"寳"/utf8>>) -> ?index_type_over;
get_index_word(<<"甲"/utf8>>) -> ?index_type_over;
get_index_word(<<"庆"/utf8>>) -> ?index_type_over;
get_index_word(<<"青"/utf8>>) -> ?index_type_over;
get_index_word(<<"林"/utf8>>) -> ?index_type_over;
get_index_word(<<"琳"/utf8>>) -> ?index_type_over;
get_index_word(<<"礼"/utf8>>) -> ?index_type_over;
get_index_word(<<"李"/utf8>>) -> ?index_type_over;
get_index_word(<<"理"/utf8>>) -> ?index_type_over;
get_index_word(<<"磕"/utf8>>) -> ?index_type_over;
get_index_word(<<"克"/utf8>>) -> ?index_type_over;
get_index_word(<<"墙"/utf8>>) -> ?index_type_over;
get_index_word(<<"强"/utf8>>) -> ?index_type_over;
get_index_word(<<"彭"/utf8>>) -> ?index_type_over;
get_index_word(<<"媛"/utf8>>) -> ?index_type_over;
get_index_word(_) ->
    undefined.

%% --------------------- 检测钻石哥、广告 ------------------------

is_ad(Lev, _Msg) when Lev > 60 -> true;
is_ad(_Lev, Msg) when is_binary(Msg) ->
    case do_check(Msg, ?keyword_index_ad, <<>>) of 
        true -> do_check_ad(Msg, ?keyword_index_ad, <<>>);
        Ret -> Ret 
    end.

do_check_ad(<<>>, _Tab, _Buff) -> true;
do_check_ad(Bin, Tab, Buff) ->
    {Word, Rest} = get_word_ad(Bin),
    Word1 = to_up(Word),
    NewBuff = <<Buff/binary, Word1/binary>>,
    case get_index(Tab, NewBuff) of
    ?index_type_continue -> do_check_ad(Rest, Tab, NewBuff);        %% 部分关键字
    ?index_type_over -> {false, NewBuff}; 
    ?index_type_include -> {false, NewBuff};
    _ ->
        case byte_size(Buff) of
        0 -> do_check_ad(Rest, Tab, <<>>);           %% 首字符
        _ -> %% 非首字符，丢弃buff再查一下当前字符
            {_Word, BuffRest} = get_word_ad(Buff),
            %% ?DEBUG("===~ts == ~ts", [Buff, BuffRest]),
            do_check_ad(<<BuffRest/binary, Bin/binary>>, Tab, <<>>) %% 丢弃一个字符 重新开始
        end
    end.
get_word_ad(<<>>) -> {<<>>, <<>>};
get_word_ad(<<" "/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"~"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"〜"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<","/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"，"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<":"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"："/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"."/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"。"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<";"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"；"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"-"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"_"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"="/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"+"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"*"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"&"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"^"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"…"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"%"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"$"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"#"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"@"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"!"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"！"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"|"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"？"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"?"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"'"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"‘"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"\""/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"“"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"`"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"·"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"("/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<")"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"["/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"]"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"{"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"}"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"（"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"）"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"【"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"】"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"「"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"」"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"/"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"／"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"\\"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"、"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"\n"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<"\t"/utf8, Rest/binary>>) -> get_word_ad(Rest);
get_word_ad(<<H:8, Rest/binary>>) when H =< 127 -> %% ASCII
    if 
        H >= $0 andalso H =< $9 ->
            get_num_word_ad(Rest, <<H>>);
        H >= $a andalso H =< $z ->
            get_letter_word_ad(Rest, <<H>>);
        H >= $A andalso H =< $Z ->
            get_letter_word_ad(Rest, <<H>>);
        true ->
            {<<H>>, Rest} 
    end;  
get_word_ad(<<H:8, B:1/binary, Rest/binary>>) when H >= 192, H =< 223 -> {<<H:8, B/binary>>, Rest};   %% 2位
get_word_ad(<<H:8, B:2/binary, Rest/binary>>) when H >= 224, H =< 239 -> {<<H:8, B/binary>>, Rest};   %% 3位
get_word_ad(<<H:8, B:3/binary, Rest/binary>>) when H >= 240, H =< 247 -> {<<H:8, B/binary>>, Rest};   %% 4位
get_word_ad(<<H:8, B:4/binary, Rest/binary>>) when H >= 248, H =< 251 -> {<<H:8, B/binary>>, Rest};   %% 5位
get_word_ad(<<H:8, B:5/binary, Rest/binary>>) when H >= 252, H =< 253 -> {<<H:8, B/binary>>, Rest};   %% 6位
get_word_ad(<<H:8, Rest/binary>>) -> {<<H>>, Rest}.

get_word(<<H:8, Rest/binary>>) when H =< 127 ->   %% ASCII
    if 
        H >= $0 andalso H =< $9 ->
            get_num_word_ad(Rest, <<H>>);
        H >= $a andalso H =< $z ->
            get_letter_word_ad(Rest, <<H>>);
        H >= $A andalso H =< $Z ->
            get_letter_word_ad(Rest, <<H>>);
        true ->
            {<<H>>, Rest} 
    end;  
get_word(<<H:8, B:1/binary, Rest/binary>>) when H >= 192, H =< 223 -> {<<H:8, B/binary>>, Rest};   %% 2位
get_word(<<H:8, B:2/binary, Rest/binary>>) when H >= 224, H =< 239 -> {<<H:8, B/binary>>, Rest};   %% 3位
get_word(<<H:8, B:3/binary, Rest/binary>>) when H >= 240, H =< 247 -> {<<H:8, B/binary>>, Rest};   %% 4位
get_word(<<H:8, B:4/binary, Rest/binary>>) when H >= 248, H =< 251 -> {<<H:8, B/binary>>, Rest};   %% 5位
get_word(<<H:8, B:5/binary, Rest/binary>>) when H >= 252, H =< 253 -> {<<H:8, B/binary>>, Rest};   %% 6位
get_word(<<H:8, Rest/binary>>) -> {<<H>>, Rest}.


%% 获取连续数字
get_num_word_ad(<<>>, Num) ->
    {Num, <<>>};
get_num_word_ad(<<H:8, Rest/binary>>, Num) when H >= $0 andalso H =< $9 ->
    get_num_word_ad(Rest, <<Num/binary, H:8>>);
get_num_word_ad(Rest, Num) ->
    {Num, Rest}.

%% 获取连续单词
get_letter_word_ad(<<>>, Word) ->
    {Word, <<>>};
get_letter_word_ad(<<H:8, Rest/binary>>, Word) when H >= $a andalso H =< $z ->
    get_letter_word_ad(Rest, <<Word/binary, H:8>>);
get_letter_word_ad(<<H:8, Rest/binary>>, Word) when H >= $A andalso H =< $Z ->
    get_letter_word_ad(Rest, <<Word/binary, H:8>>);
get_letter_word_ad(Rest, Word) ->
    {Word, Rest}.

%% 获取广告类型
ad_type(Str) ->
    case ets:lookup(keyword_ad, Str) of
        [{Str, Type}] -> Type;
        _ -> 0
    end.

%% ======================= 初始化、重载 =======================

%% @spec init_index() -> ok | {error, Reason}
%% @doc 初始化索引
init_index(Tab, Data) ->
    case ets:info(Tab) of
    undefined -> {error, not_exists_tab};
    _ ->
        ets:delete_all_objects(Tab),
        [word_init(unicode:characters_to_binary(WordStr), Tab, <<>>)|| WordStr <- Data],
        ok
    end.

list_data() ->
    [
        "充值"
        ,"冲值"
        ,"出售"
        ,"卖号"
        ,"GM"
        ,"指导员"
        ,"管理员"
        ,"官网"
        ,"客服"
        ,"通知"
        ,"系统"
        ,"官方"
        ,"公告"
        ,"告示"
        ,"颁奖"
        ,"奖励"
        ,"领奖"
        ,"发奖"
        ,"送礼"
        ,"好礼"
        ,"豪礼"
        ,"礼品"
        ,"礼物"
        ,"专员"
        ,"提示"
        ,"信息"
        ,"获奖"
        ,"抽奖"
        ,"派送"
        ,"派奖"
        ,"派礼"
        ,"32395"
        ,"下线联系"
        ,"QQ"
        ,"放送"
        ,"领取码"
        ,"幸运码"
        ,"领取"
        ,"名额"
        ,"已被"
        ,"职员"
        ,"抽选"
        ,"回馈"
        ,"真情"
        ,"万元"
        ,"商务"
        ,"免费Q"
        ,"裸聊"
        ,"倮聊"
        ,"神秘人"
        ,"公众号"
        ,"策划"
        ,"技术"
    ].

%% @spec init_ad() -> void()
%% @doc 初始化钻石哥关键字库
init_ad() ->
    ?INFO("成功加载钻石哥关键字库！"),
    Sql = "SELECT `content`, `type` FROM `mod_keywords` where status = 1",
    case db:get_all(Sql) of
        {ok, Data} ->
            ets:delete_all_objects(keyword_ad),
            F = fun([X,?keyword_type_replace], {L1, L2}) ->
                        {[X|L1], L2};
                   ([X,T], {L1, L2}) ->
                        X1 = unicode:characters_to_binary(string:to_upper(unicode:characters_to_list(X))),
                        ets:insert(keyword_ad, {X1,T}),
                        {L1, [X | L2]}
            end,
            {L3, L4} = lists:foldl(F, {[], []}, Data),
            init_index(?keyword_index3, L3),
            init_index(?keyword_index_ad, L4);
        _Reason ->
            ?ERR("钻石哥关键字库初始化失败!~w", [_Reason])
    end.

%% ======================= gen_server =======================

start_link()->
    ?INFO("~w 启动...", [?MODULE]),
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 关闭服务器时回调
stop() ->
    ?INFO("关闭~w...", [?MODULE]),
    ok.

init([])->
    ets:new(?keyword_index, [named_table, set, public]),
    ets:new(?keyword_index2, [named_table, set, public]),
    ets:new(?keyword_index3, [named_table, set, public]),
    ets:new(?keyword_index_ad, [named_table, set, public]),
    ets:new(keyword_ad, [set, named_table, public, {keypos, 1}]),   %% 钻石哥关键字库
    self() ! reload,
    {ok, #state{}}.

handle_cast(_Event, State) ->
    {noreply, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_info(reload, State) ->
    init_index(?keyword_index, keywords_data:list()),
    init_index(?keyword_index2, list_data()),
    init_ad(),
    {noreply, State};

%% 重新加载钻石哥关键字库
handle_info(reload_ad, State) ->
    init_ad(),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

%% hidden
terminate(normal, _State) ->
    ok;

terminate(Reason, _State) ->
    ?ERR("~w 异常结束 ~w", [?MODULE, Reason]),
    ok.

%% hidden
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
