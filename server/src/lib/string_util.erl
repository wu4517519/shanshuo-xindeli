%% ---------------------------------------
%% string工具函数
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(string_util).
-export([
        %% 字符转换
        to_lower/1, to_upper/1, to_float/1, to_byte/1, to_string/1,

        %% 字符串修正类
        trim/1, trim/2, ltrim/1, ltrim/2, rtrim/1, rtrim/2,

        %% 字符串获取
        line_num/1, line_sub/3,

        %% 分割合并
        implode/2, implode_to_binary/2,
        explode/2, explode_chr/2, concat/1,

        %% 编码类
        md5/1, rand_hex/1, rand_word/1, urlencode/1, escape_uri/1,
        sha1/2, sha/1,
        name_width/1,

        %% 查询类
        regexp/2, utf8_len/1, utf8_len2/1,
        gbk_len/1, gbk_len2/1, string_width/1, binary_implode/2,
        get_word/1, 
        sub/2,
        sub_en/2
    ]
).
%% -include("common.hrl").
%% " \t\n\r\0\x0B"
-define(trim_def, [32,9,10,13,0,11]).

%% @spec to_lower(Str) -> Str2
%% Str = string()
%% Str2 = string()
%% @doc 转换为小写字符
to_lower(Str) ->
    to_lower(Str, []).
to_lower([C|Cs], Acc) when C >= $A, C =< $Z ->
    to_lower(Cs, [C+($a-$A)| Acc]);
to_lower([C|Cs], Acc) ->
    to_lower(Cs, [C| Acc]);
to_lower([], Acc) ->
    lists:reverse(Acc).

%% @spec to_upper(Str) -> Str2
%% Str = string()
%% Str2 = string()
%% @doc 转换为大写字符
to_upper(Str) ->
    to_upper(Str, []).
to_upper([C|Cs], Acc) when C >= $a, C =< $z ->
    to_upper(Cs, [C-($a-$A)| Acc]);
to_upper([C|Cs], Acc) ->
    to_upper(Cs, [C| Acc]);
to_upper([], Acc) ->
    lists:reverse(Acc).

%% @spec to_float(Str) -> float()
%% @doc 转为浮点值
%% to_float("12.21") -> 12.12
%% to_float("12") -> 12.0
to_float(Str) ->
    Str2 = [Chr||Chr <- Str, (Chr >= $0 andalso Chr =< $9) orelse Chr == $.],
    case string:chr(Str2, $.) > 0 of
    false -> list_to_integer(Str2) * 1.0;
    true -> list_to_float(Str2)
    end.

%% @spec to_byte(Str) -> float()
%% @doc 转为字节
%% string_util:to_byte("12.21k") -> 12503
%% to_byte("12m") -> 12884901888
to_byte(Str) ->
    Arg =
    case to_lower(lists:reverse(Str)) of
    [$k|_] -> 1024;
    [$m|_] -> 1048576;
    [$g|_] -> 1073741824;
    [$t|_] -> 1099511627776;
    [$b,$k|_] -> 1024;
    [$b,$m|_] -> 1048576;
    [$b,$g|_] -> 1073741824;
    [$b,$t|_] -> 1099511627776;
    _ -> 1
    end,
    util:uint(to_float(Str) * Arg).

%% @spec trim(Str) -> Str2
%% Str = string()
%% Chars = string()
%% Str2 = string()
%% @doc 两边除掉一些默认字符
%% " \t\n\r\0\x0B" 即[$\s,$\t,$\n,$\r,$\0,$\x0B]
trim(Str) ->
    trim(Str, ?trim_def).

%% @spec trim(Str) -> Str2
%% Str = string()
%% Chars = string()
%% Str2 = string()
%% @doc 两边除掉一些默认字符
%% " \t\n\r\0\x0B" 即[$\s,$\t,$\n,$\r,$\0,$\x0B]
trim(Str, Chars) ->
    rtrim(ltrim(Str, Chars), Chars).

%% @spec ltrim(Str) -> Str2
%% Str = string()
%% Str2 = string()
%% @doc 左边除掉默认字符
%% " \t\n\r\0\x0B" 即[$\s,$\t,$\n,$\r,$\0,$\x0B]
ltrim(Str) ->
    ltrim(Str, ?trim_def).

%% @spec ltrim(Str, Chars) -> Str2
%% Str = string()
%% Chars = string()
%% Str2 = string()
%% @doc 左边除掉特定字符
ltrim([], _Chars) -> [];
ltrim(L = [C|T], Chars) ->
    case lists:member(C, Chars) of
    true -> ltrim(T, Chars);
    false -> L
    end.

%% @spec rtrim(Str) -> Str2
%% Str = string()
%% Str2 = string()
%% @doc 右边除掉默认字符
%% " \t\n\r\0\x0B" 即[$\s,$\t,$\n,$\r,$\0,$\x0B]
rtrim(Str) ->
    rtrim(Str, ?trim_def).

    %% @spec ltrim(Str, Chars) -> Str2
%% Str = string()
%% Chars = string()
%% Str2 = string()
%% @doc 右边除掉特定字符
rtrim(Str, Chars) ->
    lists:reverse(ltrim(lists:reverse(Str), Chars)).

%% @spec line_num(Str) -> int()
%% Str = string()
%% @doc 返回行数
line_num(Str) ->
    string:words(Str, $\n).

%% @spec line_sub(Str, StartLine, LineNum) -> [Line]
%% Str = string()
%% StartLine = int()
%% LineNum = int()
%% Line = string()
%% @doc 返回指定部分每行符
line_sub(Str, StartLine, LineNum) ->
    Lines = explode_chr(Str, $\n),
    lists:sublist(Lines, StartLine, LineNum).

%% @spec implode(StrList, Sign) -> string()
%% StrList = [list()]
%% Sign = list()
%% @doc 加入分隔符
implode(StrList, Sign) ->
    string:join(StrList, Sign).

%% @spec implode_to_binary(StrList, Sign) -> binary()
%% StrList = [list()]
%% Sign = list()
%% @doc 加入分隔符
implode_to_binary(StrList, Sign) ->
    erlang:list_to_binary(string:join(StrList, Sign)).

%% @spec implode(BitStrList, Sign) -> string()
%% StrList = [list()]
%% Sign = list()
%% @doc 加入分隔符
binary_implode([], _BitSign)-><<>>;
binary_implode([BitStr|L], BitSign)->
    binary_implode(L, BitStr, BitSign).

binary_implode([], BitMsg, _BitSign)->BitMsg;
binary_implode([BitStr|L], BitMsg, BitSign)->
    binary_implode(L, util:format_ex("~s~s~s",[BitMsg,BitSign,BitStr]), BitSign).
%% @spec explode(Str, Sign) -> [list()]
%% Str = list() | binary()
%% Glue = list() | binary()
%% @doc 根据分隔符拆分（等价于string:tokens/2，没有空字符
explode(Str, Sign) when is_binary(Str) ->
    explode(binary_to_list(Str), Sign);
explode(Str, Sign) when is_binary(Sign) ->
    explode(Str, binary_to_list(Sign));
explode(Str, Sign) ->
    string:tokens(Str, Sign).

%% @spec explode_chr(Str, Char) -> [string()]
%% Str = string()|binary()
%% Char = int()
%% @doc 根据单个分隔符进行拆分（会出现空字符
explode_chr(Str, Char) when is_binary(Str) ->
    explode(binary_to_list(Str), Char);
explode_chr(Str, Char) ->
    explode_chr_f1(Str, Char, [], []).

explode_chr_f1([], _Char, Buffer, Res) ->
    lists:reverse([lists:reverse(Buffer)|Res]);
explode_chr_f1([Char|T], Char, Buffer, Res) ->
    explode_chr_f1(T, Char, [], [lists:reverse(Buffer)|Res]);
explode_chr_f1([C|T], Char, Buffer, Res) ->
    explode_chr_f1(T, Char, [C|Buffer], Res).

concat(TermList) ->
    lists:flatmap(fun to_string/1, TermList).

to_string(X) when is_integer(X) -> integer_to_list(X);
to_string(X) when is_float(X)   -> float_to_list(X);
to_string(X) when is_atom(X)    -> atom_to_list(X);
to_string(X) when is_binary(X)  -> unicode:characters_to_list(X);
to_string(X) when is_list(X)    -> X.

%% @spec md5(Str) -> Bin
%% Str = string() | binary()
%% Bin = binary()
%% @doc md5编码
md5(Str) when is_list(Str) ->
    erlang:list_to_binary([
        case erlang:integer_to_list(N, 16) of
        Sub when length(Sub) == 2 -> to_lower(Sub);
        Sub when length(Sub) == 1 -> [$0|to_lower(Sub)];
        _ -> "00"
        end
        || N <- erlang:binary_to_list(crypto:hash(md5, Str))
    ]);
md5(Str) when is_binary(Str) ->
    md5(erlang:binary_to_list(Str)).

%% @spec sha1(Key, Data) -> Bin
%% Key = Data = string() | binary()
%% Bin = binary()
%% @doc sha1加密算法
sha1(Key, Data) ->
    <<Mac:160/integer>> = crypto:hmac(sha, Key, Data),
    lists:flatten(io_lib:format("~40.16.0b", [Mac])).

%% @doc 生成16位格式的sha值
-spec sha(iodata()) -> binary().
sha(Data) ->
    list_to_binary([io_lib:format("~2.16.0b",[N]) || N <- binary_to_list(crypto:hash(sha, Data))]).

%% @spec rand_hex(Len) -> string()
%% @doc 随机生成16进制字符
rand_hex(Len) ->
    rand_hex(Len, []).

rand_hex(0, Str) -> Str;
rand_hex(Len, Str) ->
    C =
    case util:rand(0, 15) of
    I when I =< 9 -> $0 + I;
    I -> $a + I - 10
    end,
    rand_hex(Len - 1, [C|Str]).

rand_word(Len) ->
    rand_word(Len, []).
rand_word(0, Str) -> Str;
rand_word(Len, Str) ->
    C =
    case util:rand($a, $z + 10) of
    I when I > $z -> I - $z - 1 + $0;
    I -> I
    end,
    rand_word(Len - 1, [C|Str]).



%% @spec regexp(Text, Keywords) -> bool()
%% Text = string()
%% Keywords = list()
%% @doc 检查文本中是否含有指定的关键词
regexp(_Text, []) -> false;
regexp(Text, [H | L]) ->
    case re:run(Text, H, [{capture, none}, caseless, unicode]) of
    match -> true;
    _ -> regexp(Text, L)
    end.

%% @spec utf8_len(Str) -> int()
%% Str = list() | binary()
%% @doc utf8字符长度
utf8_len(Str) ->
    {AsciiNum, Utf8Num} = utf8_len2(Str),
    AsciiNum + Utf8Num.

%% @spec utf8_len2(Str) -> {AsciiNum, Utf8Num}
%% Str = list() | binary()
%% AsciiNum = int()
%% Utf8Num = int()
%% @doc utf8字符长度，分两部分返回ASCII和utf8
utf8_len2(Str) when is_list(Str) -> utf8_len2_f1(list_to_binary(Str), 0, 0);
utf8_len2(Str) when is_binary(Str) -> utf8_len2_f1(Str, 0, 0).

utf8_len2_f1(<<>>, AsciiNum, Utf8Num) -> {AsciiNum, Utf8Num};
utf8_len2_f1(<<H:8, Rest/binary>>, AsciiNum, Utf8Num) when H =< 127 -> utf8_len2_f1(Rest, AsciiNum + 1, Utf8Num);     %% ASCII
utf8_len2_f1(<<H:8, _B:1/binary, Rest/binary>>, AsciiNum, Utf8Num) when H >= 192, H =< 223 -> utf8_len2_f1(Rest, AsciiNum, Utf8Num + 1);   %% 2位
utf8_len2_f1(<<H:8, _B:2/binary, Rest/binary>>, AsciiNum, Utf8Num) when H >= 224, H =< 239 -> utf8_len2_f1(Rest, AsciiNum, Utf8Num + 1);   %% 3位
utf8_len2_f1(<<H:8, _B:3/binary, Rest/binary>>, AsciiNum, Utf8Num) when H >= 240, H =< 247 -> utf8_len2_f1(Rest, AsciiNum, Utf8Num + 1);   %% 4位
utf8_len2_f1(<<H:8, _B:4/binary, Rest/binary>>, AsciiNum, Utf8Num) when H >= 248, H =< 251 -> utf8_len2_f1(Rest, AsciiNum, Utf8Num + 1);   %% 5位
utf8_len2_f1(<<H:8, _B:5/binary, Rest/binary>>, AsciiNum, Utf8Num) when H >= 252, H =< 253 -> utf8_len2_f1(Rest, AsciiNum, Utf8Num + 1);   %% 6位
utf8_len2_f1(<<_H:8, Rest/binary>>, AsciiNum, Utf8Num) -> utf8_len2_f1(Rest, AsciiNum + 1, Utf8Num).     %% 正常的utf8字符是不会来的这里的

%% 字符宽度，1汉字=2单位长度，1数字字母=1单位长度
string_width(String) when is_binary(String) ->
    string_width(unicode:characters_to_list(String));
string_width(String) ->
    string_width(String, 0).
string_width([], Len) ->
    Len;
string_width([H | T], Len) ->
    case H > 255 of
        true ->
            string_width(T, Len + 2);
        false ->
            string_width(T, Len + 1)
    end.

%% 名字长库计算
name_width(String) when is_binary(String) ->
    name_width(unicode:characters_to_list(String));
name_width(String) ->
    name_width(String, 0).
name_width([], Len) ->
    util:ceil(Len);
name_width([H | T], Len) ->
    case H > 255 of
        true ->
            name_width(T, Len + 2);
        false ->
            name_width(T, Len + 1)
    end.

%% @spec gbk_len(Str) -> int()
%% Str = list() | binary()
%% @doc gbk字符长度
gbk_len(Str) ->
    {AsciiNum, GbkNum} = gbk_len2(Str),
    AsciiNum + GbkNum.

%% @spec gbk_len2(Str) -> {AsciiNum, GbkNum}
%% Str = list() | binary()
%% AsciiNum = int()
%% GbkNum = int()
%% @doc gbk字符长度，分两部分返回ASCII和gbk
gbk_len2(Str) when is_list(Str) -> gbk_len2_f1([], 0, 0);
gbk_len2(Str) when is_binary(Str) -> gbk_len2_f1(binary_to_list(Str), 0, 0).

gbk_len2_f1([], AsciiNum, GbkNum) -> {AsciiNum, GbkNum};
gbk_len2_f1([C|T], AsciiNum, GbkNum) when C =< 16#7F -> gbk_len2_f1(T, AsciiNum+1, GbkNum);
gbk_len2_f1([C, C2|T], AsciiNum, GbkNum)
when 16#81 =< C, C =< 16#FE, (16#40 =< C2 andalso C2 =< 16#7E) orelse (16#80 =< C2 andalso C2 =< 16#FE) ->
    gbk_len2_f1(T, AsciiNum, GbkNum + 1);
gbk_len2_f1([_C|T], AsciiNum, GbkNum) -> gbk_len2_f1(T, AsciiNum+1, GbkNum).   %% 正常的GBK字符不会来这里


%% @doc 进行URL编码（其实是提前Ascii然后加%
%% @spec urlencode(String) -> Binary
urlencode(S) when is_binary(S) ->
    urlencode(binary_to_list(S));
urlencode(S) ->
    list_to_binary([
        if
        (C >= $a andalso C =< $z) orelse (C >= $A andalso C =< $Z)
        orelse (C >= $0 andalso C =< $9) orelse (C == $.)
        orelse (C == $-) orelse (C == $_) -> C;
        true ->
            case integer_to_list(C, 16) of
            [H] -> [$%, $0|H];
            H2 -> [$%|H2]
            end
        end
        ||C <- S
    ]).

%% 类似urlencode()
escape_uri(S) when is_list(S) ->
    escape_uri(unicode:characters_to_binary(S));
escape_uri(<<C:8, Cs/binary>>) when C >= $a, C =< $z ->
    [C] ++ escape_uri(Cs);
escape_uri(<<C:8, Cs/binary>>) when C >= $A, C =< $Z ->
    [C] ++ escape_uri(Cs);
escape_uri(<<C:8, Cs/binary>>) when C >= $0, C =< $9 ->
    [C] ++ escape_uri(Cs);
escape_uri(<<C:8, Cs/binary>>) when C == $. ->
    [C] ++ escape_uri(Cs);
escape_uri(<<C:8, Cs/binary>>) when C == $- ->
    [C] ++ escape_uri(Cs);
escape_uri(<<C:8, Cs/binary>>) when C == $_ ->
    [C] ++ escape_uri(Cs);
escape_uri(<<C:8, Cs/binary>>) ->
    escape_byte(C) ++ escape_uri(Cs);
escape_uri(<<>>) ->
    "".

escape_byte(C) ->
    "%" ++ hex_octet(C).

hex_octet(N) when N =< 9 ->
    [$0 + N];
hex_octet(N) when N > 15 ->
    hex_octet(N bsr 4) ++ hex_octet(N band 15);
hex_octet(N) ->
    [N - 10 + $a].

%% hidden
%% 获取utf8字符
get_word(<<H:8, Rest/binary>>) when H =< 127 -> {<<H>>, Rest};  %% ASCII
get_word(<<H:8, B:1/binary, Rest/binary>>) when H >= 192, H =< 223 -> {<<H:8, B/binary>>, Rest};   %% 2位
get_word(<<H:8, B:2/binary, Rest/binary>>) when H >= 224, H =< 239 -> {<<H:8, B/binary>>, Rest};   %% 3位
get_word(<<H:8, B:3/binary, Rest/binary>>) when H >= 240, H =< 247 -> {<<H:8, B/binary>>, Rest};   %% 4位
get_word(<<H:8, B:4/binary, Rest/binary>>) when H >= 248, H =< 251 -> {<<H:8, B/binary>>, Rest};   %% 5位
get_word(<<H:8, B:5/binary, Rest/binary>>) when H >= 252, H =< 253 -> {<<H:8, B/binary>>, Rest};   %% 6位
get_word(<<H:8, Rest/binary>>) -> {<<H>>, Rest}.

%% 字符截取处理
sub(Bin, Len) when byte_size(Bin) =< Len -> Bin;
sub(Bin, Len) ->
    do_sub(Bin, Len, <<>>).
do_sub(Bin, Len, NewBin) ->
    {Word, Rest} = get_word(Bin),
    case Len - byte_size(Word) of 
        0 -> <<NewBin/binary, Word/binary>>;
        Len1 when Len1 < 0 -> NewBin;
        Len1 -> do_sub(Rest, Len1, <<NewBin/binary, Word/binary>>)
    end.

sub_en(Bin, Len) when byte_size(Bin) =< Len -> Bin;
sub_en(Bin, Len) ->
    do_sub_en(Bin, Len, <<>>).
do_sub_en(<<>>,  _Len, NewBin) ->
    NewBin;
do_sub_en(_, 0, NewBin) ->
    NewBin;
do_sub_en(Bin, Len, NewBin) ->
    {Word, Rest} = get_word(Bin),
    case byte_size(Word) of 
        1 -> do_sub_en(Rest, Len - 1, <<NewBin/binary, Word/binary>>);
        _ -> do_sub_en(Rest, Len, NewBin) 
    end.

