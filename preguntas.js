.pragma library
// Banco de preguntas del juego "Preguntas" (Preguntas.qml).
// Cada pregunta: [pregunta, respuesta correcta, incorrecta, incorrecta, incorrecta].
// El juego mezcla el orden de las respuestas en cada pregunta.
// Matemática no está en el banco: se arma una cuenta nueva cada vez (matematica()).
// Para sumar preguntas, agregar filas con el mismo formato.

var temas = ["Matemática", "Cultura general", "Música", "Cine", "Geografía", "Niños"]

// colores de la ruleta (oscuros, para que el texto blanco se lea bien)
var colores = {
    "Matemática": "#b00020",
    "Cultura general": "#0050b0",
    "Música": "#6a1fa0",
    "Cine": "#9a5a00",
    "Geografía": "#007a40",
    "Niños": "#a8006a"
}

var banco = {
    "Cultura general": [
        ["¿Cuántos días tiene un año bisiesto?", "366", "365", "364", "360"],
        ["¿Cuál es el planeta más grande del sistema solar?", "Júpiter", "Saturno", "Neptuno", "La Tierra"],
        ["¿Quién escribió «Don Quijote de la Mancha»?", "Miguel de Cervantes", "Lope de Vega", "Federico García Lorca", "Francisco de Quevedo"],
        ["¿Qué gas toman las plantas del aire para hacer la fotosíntesis?", "Dióxido de carbono", "Oxígeno", "Nitrógeno", "Helio"],
        ["¿En qué año llegó Colón a América?", "1492", "1500", "1453", "1516"],
        ["¿Cuántos jugadores tiene en cancha un equipo de fútbol?", "11", "10", "9", "12"],
        ["¿Cuál es el símbolo químico del oro?", "Au", "Ag", "Or", "Go"],
        ["¿Quién pintó la Mona Lisa?", "Leonardo da Vinci", "Miguel Ángel", "Rafael", "Botticelli"],
        ["¿Cuántos lados tiene un hexágono?", "6", "5", "7", "8"],
        ["¿Qué fecha se recuerda la Revolución de Mayo?", "25 de mayo", "9 de julio", "20 de junio", "17 de agosto"],
        ["¿Quién creó la bandera argentina?", "Manuel Belgrano", "José de San Martín", "Domingo F. Sarmiento", "Mariano Moreno"],
        ["¿En qué año se declaró la independencia argentina?", "1816", "1810", "1806", "1853"],
        ["¿Cuál es el hueso más largo del cuerpo humano?", "El fémur", "La tibia", "El húmero", "El radio"],
        ["¿Cuál es el animal terrestre más rápido?", "El guepardo", "El león", "El caballo", "La gacela"],
        ["¿Qué metal es líquido a temperatura ambiente?", "Mercurio", "Plomo", "Estaño", "Aluminio"],
        ["¿Quién escribió «Martín Fierro»?", "José Hernández", "Jorge Luis Borges", "Domingo F. Sarmiento", "Leopoldo Lugones"],
        ["¿Cuántos minutos tiene un día?", "1440", "1200", "1340", "1640"],
        ["¿Qué científico formuló la teoría de la relatividad?", "Albert Einstein", "Isaac Newton", "Galileo Galilei", "Nikola Tesla"],
        ["¿Qué órgano bombea la sangre por el cuerpo?", "El corazón", "El hígado", "Los pulmones", "Los riñones"],
        ["¿En qué deporte se destacó Manu Ginóbili?", "Básquet", "Tenis", "Fútbol", "Rugby"],
        ["¿Qué número es la L en números romanos?", "50", "100", "500", "10"],
        ["¿Qué idioma tiene más hablantes nativos en el mundo?", "Chino mandarín", "Inglés", "Español", "Hindi"],
        ["¿Quién fue el primer hombre en pisar la Luna?", "Neil Armstrong", "Buzz Aldrin", "Yuri Gagarin", "Michael Collins"],
        ["¿A qué temperatura hierve el agua al nivel del mar?", "100 grados", "90 grados", "80 grados", "120 grados"],
        ["¿Cuántas patas tiene una araña?", "8", "6", "10", "12"],
        ["¿Quién escribió «Cien años de soledad»?", "Gabriel García Márquez", "Mario Vargas Llosa", "Julio Cortázar", "Pablo Neruda"],
        ["¿Cuál es el océano más grande?", "El Pacífico", "El Atlántico", "El Índico", "El Ártico"],
        ["¿Qué vitamina produce el cuerpo con la luz del sol?", "Vitamina D", "Vitamina C", "Vitamina A", "Vitamina B12"],
        ["¿Cuántos años tiene un siglo?", "100", "1000", "50", "10"],
        ["¿Qué prócer cruzó los Andes con el Ejército de los Andes?", "José de San Martín", "Simón Bolívar", "Manuel Belgrano", "Bernardo O'Higgins"]
    ],
    "Música": [
        ["¿Quién compuso el tango «La cumparsita»?", "Gerardo Matos Rodríguez", "Carlos Gardel", "Astor Piazzolla", "Enrique Santos Discépolo"],
        ["¿Qué instrumento tocaba Astor Piazzolla?", "Bandoneón", "Piano", "Violín", "Guitarra"],
        ["¿Qué banda grabó «De música ligera»?", "Soda Stereo", "Los Redondos", "Sumo", "Virus"],
        ["¿Quién era el cantante de Soda Stereo?", "Gustavo Cerati", "Charly García", "Fito Páez", "Luis Alberto Spinetta"],
        ["¿De qué ciudad eran los Beatles?", "Liverpool", "Londres", "Manchester", "Dublín"],
        ["¿Cuántas cuerdas tiene una guitarra criolla?", "6", "4", "5", "12"],
        ["¿A quién llamaban «el Rey del Pop»?", "Michael Jackson", "Elvis Presley", "Prince", "Freddie Mercury"],
        ["¿A quién llamaban «el Rey del Rock»?", "Elvis Presley", "Michael Jackson", "Chuck Berry", "Mick Jagger"],
        ["¿Qué cantante argentina era conocida como «la Negra»?", "Mercedes Sosa", "Soledad Pastorutti", "Tita Merello", "Lolita Torres"],
        ["¿Qué compositor siguió componiendo después de quedarse sordo?", "Beethoven", "Mozart", "Bach", "Chopin"],
        ["¿Cuántas notas tiene la escala do, re, mi, fa, sol, la, si?", "7", "5", "8", "12"],
        ["¿En qué banda cantaba Freddie Mercury?", "Queen", "The Rolling Stones", "Led Zeppelin", "Pink Floyd"],
        ["¿Qué ritmo es típico de Córdoba?", "El cuarteto", "El chamamé", "La zamba", "El candombe"],
        ["¿De qué provincia es típico el chamamé?", "Corrientes", "Mendoza", "Salta", "Santa Cruz"],
        ["¿Qué banda canta «Ciudad mágica»?", "Tan Biónica", "Miranda!", "Babasónicos", "Los Pericos"],
        ["¿Qué banda grabó «Muchacha ojos de papel»?", "Almendra", "Sui Generis", "Manal", "Los Gatos"],
        ["¿Con qué banda empezó Charly García?", "Sui Generis", "Serú Girán", "La Máquina de Hacer Pájaros", "Almendra"],
        ["¿Qué instrumento tiene 88 teclas?", "El piano", "El acordeón", "El bandoneón", "El arpa"],
        ["¿Quién compuso «Las cuatro estaciones»?", "Antonio Vivaldi", "Johann Sebastian Bach", "Wolfgang Amadeus Mozart", "Joseph Haydn"],
        ["¿Qué cantante de tango murió en un accidente de avión en Medellín?", "Carlos Gardel", "Roberto Goyeneche", "Julio Sosa", "Edmundo Rivero"],
        ["¿Qué banda tenía al Indio Solari como cantante?", "Patricio Rey y sus Redonditos de Ricota", "Soda Stereo", "Sumo", "Divididos"],
        ["¿Quién canta «Bichota»?", "Karol G", "Shakira", "Becky G", "Rosalía"],
        ["¿De qué país es Shakira?", "Colombia", "México", "Venezuela", "Puerto Rico"],
        ["¿Quién canta «Despacito» junto a Daddy Yankee?", "Luis Fonsi", "Ozuna", "J Balvin", "Maluma"],
        ["¿Qué tipo de instrumento es la quena?", "De viento", "De cuerda", "De percusión", "De teclado"],
        ["¿Qué productor argentino es famoso por sus «sessions» con otros artistas?", "Bizarrap", "Duki", "Paulo Londra", "Trueno"],
        ["¿Qué banda argentina grabó «Matador»?", "Los Fabulosos Cadillacs", "Los Auténticos Decadentes", "Los Pericos", "Bersuit Vergarabat"],
        ["¿Quién compuso la música del Himno Nacional Argentino?", "Blas Parera", "Vicente López y Planes", "Juan Pedro Esnaola", "Juan Bautista Alberdi"],
        ["¿Qué banda grabó «Smells Like Teen Spirit»?", "Nirvana", "Pearl Jam", "Metallica", "Guns N' Roses"],
        ["¿Cuántas líneas tiene un pentagrama?", "5", "4", "6", "7"]
    ],
    "Cine": [
        ["¿Qué película argentina ganó el Óscar en 2010?", "El secreto de sus ojos", "Relatos salvajes", "Nueve reinas", "Argentina, 1985"],
        ["¿Cuál fue la primera película argentina que ganó el Óscar?", "La historia oficial", "Camila", "Esperando la carroza", "Tango feroz"],
        ["¿Quién dirigió «Titanic»?", "James Cameron", "Steven Spielberg", "Martin Scorsese", "Christopher Nolan"],
        ["¿Quién dirigió «Jurassic Park»?", "Steven Spielberg", "James Cameron", "George Lucas", "Robert Zemeckis"],
        ["¿Qué actor protagoniza «El secreto de sus ojos»?", "Ricardo Darín", "Diego Peretti", "Leonardo Sbaraglia", "Peter Lanzani"],
        ["¿Qué actor hizo de Jack en «Titanic»?", "Leonardo DiCaprio", "Brad Pitt", "Matt Damon", "Tom Cruise"],
        ["¿En qué saga aparece Darth Vader?", "Star Wars", "Star Trek", "Matrix", "Alien"],
        ["¿Qué película de 2022 cuenta el Juicio a las Juntas?", "Argentina, 1985", "El clan", "La odisea de los giles", "Elefante blanco"],
        ["¿Quién dirigió «Relatos salvajes»?", "Damián Szifron", "Juan José Campanella", "Pablo Trapero", "Fabián Bielinsky"],
        ["¿Quién dirigió «Nueve reinas»?", "Fabián Bielinsky", "Damián Szifron", "Juan José Campanella", "Santiago Mitre"],
        ["¿Cómo se llama el joven mago de los libros de J. K. Rowling?", "Harry Potter", "Frodo Bolsón", "Merlín", "Gandalf"],
        ["¿Qué película dice «La vida es como una caja de bombones»?", "Forrest Gump", "Pulp Fiction", "Cadena perpetua", "El rey león"],
        ["¿Quién dirigió «El Padrino»?", "Francis Ford Coppola", "Martin Scorsese", "Stanley Kubrick", "Brian De Palma"],
        ["¿En qué película Francella y Brandoni son un marchand y un pintor?", "Mi obra maestra", "El ciudadano ilustre", "Granizo", "Corazón de león"],
        ["¿Quién protagoniza «Granizo», la del meteorólogo?", "Guillermo Francella", "Ricardo Darín", "Adrián Suar", "Diego Peretti"],
        ["¿Cómo se llama el vagabundo de bombín y bastón de Chaplin?", "Charlot", "Mister Bean", "Cantinflas", "Tarzán"],
        ["¿Qué estudio hizo «Toy Story»?", "Pixar", "DreamWorks", "Studio Ghibli", "Illumination"],
        ["¿En qué película animada el protagonista es el león Simba?", "El rey león", "Madagascar", "Zootopia", "Kung Fu Panda"],
        ["¿En qué año se estrenó «Titanic»?", "1997", "1995", "1999", "2001"],
        ["¿Qué actor hace de Iron Man en las películas de Marvel?", "Robert Downey Jr.", "Chris Evans", "Chris Hemsworth", "Mark Ruffalo"],
        ["¿Quién dirigió «El origen» (Inception)?", "Christopher Nolan", "Ridley Scott", "Denis Villeneuve", "David Fincher"],
        ["¿Cuál es el premio más famoso del cine de Hollywood?", "El Óscar", "El Grammy", "El Emmy", "El Martín Fierro"],
        ["¿En qué ciudad se entrega la Palma de Oro?", "Cannes", "Venecia", "Berlín", "San Sebastián"],
        ["¿En qué película de Campanella Darín es dueño de un restaurante?", "El hijo de la novia", "Luna de Avellaneda", "Nueve reinas", "Carancho"],
        ["¿Qué película cuenta la lucha por salvar un club de barrio?", "Luna de Avellaneda", "Elefante blanco", "El hijo de la novia", "Esperando la carroza"],
        ["¿Quién hacía de Mamá Cora en «Esperando la carroza»?", "Antonio Gasalla", "Luis Brandoni", "China Zorrilla", "Darío Grandinetti"],
        ["¿En qué saga Frodo tiene que destruir el Anillo Único?", "El Señor de los Anillos", "Harry Potter", "Las crónicas de Narnia", "Star Wars"],
        ["¿Qué actriz hizo de Rose en «Titanic»?", "Kate Winslet", "Nicole Kidman", "Julia Roberts", "Gwyneth Paltrow"],
        ["¿En qué película de terror aparece el payaso Pennywise?", "It (Eso)", "El conjuro", "Scream", "Annabelle"],
        ["¿Qué película de Disney tiene a una princesa con poderes de hielo?", "Frozen", "Enredados", "Moana", "Valiente"]
    ],
    "Niños": [
        ["¿De qué país es el youtuber Fede Vigevani?", "Uruguay", "Argentina", "México", "España"],
        ["¿Con qué youtuber famoso de Estados Unidos hizo videos Fede Vigevani?", "MrBeast", "El Rubius", "Ibai", "Luisito Comunica"],
        ["¿Cómo se llama el show en vivo de Fede Vigevani?", "El Mundo de Fede", "La Casa de Fede", "Fede en Vivo", "Fede y sus Amigos"],
        ["¿En qué ciudad vive Fede Vigevani?", "Ciudad de México", "Montevideo", "Buenos Aires", "Madrid"],
        ["¿Con qué tipo de videos empezó Fede Vigevani?", "Bromas", "Recetas de cocina", "Clases de matemática", "Videos de autos"],
        ["Además de youtuber, ¿qué más es Fede Vigevani?", "Músico", "Futbolista", "Médico", "Piloto de avión"],
        ["¿A qué youtuber hispano superó Fede Vigevani en suscriptores en 2024?", "JuegaGerman", "El Rubius", "Ibai", "AuronPlay"],
        ["¿De qué país es el youtuber MrBeast?", "Estados Unidos", "Inglaterra", "Canadá", "Australia"],
        ["¿Cómo se llama de verdad MrBeast?", "Jimmy Donaldson", "Jimmy Fallon", "John Smith", "Mike Brown"],
        ["¿Cómo se llama la marca de chocolates de MrBeast?", "Feastables", "Milka", "Beast Choco", "Toblerone"],
        ["¿Cómo se llama el programa de concursos de MrBeast?", "Beast Games", "Beast Show", "MrBeast Kids", "El Juego del Calamar"],
        ["¿De qué país es el youtuber El Rubius?", "España", "México", "Argentina", "Chile"],
        ["¿Cómo se llama de verdad El Rubius?", "Rubén Doblas", "Rubén Darío", "Raúl Díaz", "Roberto Gómez"],
        ["¿De qué país es Ibai?", "España", "Argentina", "Uruguay", "Colombia"],
        ["¿Cómo se llama el evento de boxeo entre youtubers que organiza Ibai?", "La Velada del Año", "La Pelea de Fede", "El Mundial Gamer", "La Copa Twitch"],
        ["¿De qué país es Luisito Comunica?", "México", "España", "Chile", "Perú"],
        ["¿De qué son los videos de Luisito Comunica?", "Viajes por el mundo", "Recetas", "Dibujitos", "Clases de guitarra"],
        ["¿Cómo se llama la serie animada de Mikecrack?", "Las Perrerías de Mike", "Las Aventuras de Fede", "Mike y sus Gatos", "El Mundo de Mike"],
        ["¿Qué animal es Mikecrack en sus dibujitos?", "Un perro", "Un gato", "Un dinosaurio", "Un conejo"],
        ["¿A qué juego juegan Mikecrack y Vegetta777 en sus videos?", "Minecraft", "Fútbol", "Ajedrez", "Truco"],
        ["¿Quiénes son Diana y Roma de Kids Diana Show?", "Hermanos", "Primos", "Mejores amigos", "Vecinos"],
        ["¿Quiénes son Las Ratitas de YouTube?", "Dos hermanas", "Dos ratones de dibujito", "Una banda de rock", "Dos hermanos futbolistas"],
        ["¿En qué canal de YouTube está La Granja de Zenón?", "El Reino Infantil", "Pocoyó", "Plim Plim", "Discovery Kids"],
        ["¿Qué animal es Bartolito?", "Un gallo", "Un pato", "Un perro", "Un caballo"],
        ["¿En qué juego se construye todo con cubos?", "Minecraft", "Fortnite", "Among Us", "Fútbol"],
        ["¿Quién era el capitán de Argentina cuando ganó el Mundial 2022?", "Lionel Messi", "Ángel Di María", "Dibu Martínez", "Julián Álvarez"],
        ["¿Cuál es el animal más grande del mundo?", "La ballena azul", "El elefante", "La jirafa", "El tiburón"],
        ["¿Qué animal salta y lleva a su cría en una bolsa?", "El canguro", "El conejo", "La rana", "El mono"],
        ["¿Qué youtuber tiene el canal con más suscriptores del mundo?", "MrBeast", "El Rubius", "Fede Vigevani", "PewDiePie"],
        ["¿De qué país es el youtuber PewDiePie?", "Suecia", "Noruega", "Alemania", "Estados Unidos"],
        ["¿De qué país es el youtuber JuegaGerman?", "Chile", "Argentina", "México", "España"],
        ["¿Cómo se llama el grupo de Mikecrack, el Trollino y Timba Vk?", "Los Compas", "Los Pibes", "Los Gamers", "Los Amigos"],
        ["¿En qué plataforma hace sus transmisiones en vivo Ibai?", "Twitch", "Netflix", "Spotify", "Disney+"],
        ["¿De qué país es el youtuber AuronPlay?", "España", "Argentina", "México", "Chile"],
        ["¿Con qué se tapa la cara Bizarrap?", "Gorra y anteojos de sol", "Una máscara", "Un casco", "Un sombrero de cowboy"],
        ["¿De qué país es Bizarrap?", "Argentina", "Uruguay", "España", "México"],
        ["¿En qué juego hay tripulantes y un impostor?", "Among Us", "Minecraft", "Fortnite", "Roblox"],
        ["¿Cómo se llama el amigo pato de Pocoyó?", "Pato", "Elly", "Loula", "Pajarito"],
        ["¿Qué animal es Loula, la amiga de Pocoyó?", "Una perrita", "Una gatita", "Una elefanta", "Una conejita"],
        ["¿Qué animal es Elly, la amiga de Pocoyó?", "Una elefanta", "Una perrita", "Una jirafa", "Una vaca"]
    ],
    "Geografía": [
        ["¿Cuál es la capital de Australia?", "Canberra", "Sídney", "Melbourne", "Perth"],
        ["¿Cuál es el río más largo de Sudamérica?", "El Amazonas", "El Paraná", "El Orinoco", "El Río de la Plata"],
        ["¿Cuál es la montaña más alta de América?", "El Aconcagua", "Ojos del Salado", "El Chimborazo", "El Denali"],
        ["¿En qué provincia están las Cataratas del Iguazú?", "Misiones", "Corrientes", "Entre Ríos", "Formosa"],
        ["¿Cuál es la capital de Chubut?", "Rawson", "Trelew", "Comodoro Rivadavia", "Puerto Madryn"],
        ["¿Cuál es la capital de Brasil?", "Brasilia", "Río de Janeiro", "San Pablo", "Salvador"],
        ["¿Cuántas provincias tiene la Argentina?", "23", "24", "22", "25"],
        ["¿Cuál es el país más grande del mundo?", "Rusia", "Canadá", "China", "Estados Unidos"],
        ["¿En qué provincia está el glaciar Perito Moreno?", "Santa Cruz", "Tierra del Fuego", "Chubut", "Río Negro"],
        ["¿Con cuántos países limita la Argentina?", "5", "4", "6", "3"],
        ["¿Cuál es la capital de Canadá?", "Ottawa", "Toronto", "Montreal", "Vancouver"],
        ["¿Cuál es el desierto cálido más grande del mundo?", "El Sahara", "Atacama", "Gobi", "Kalahari"],
        ["¿Cuál es la ciudad más austral de la Argentina?", "Ushuaia", "Río Grande", "Río Gallegos", "El Calafate"],
        ["¿Cuál es la capital de Japón?", "Tokio", "Kioto", "Osaka", "Seúl"],
        ["¿Cuál de estos países no tiene salida al mar?", "Paraguay", "Chile", "Uruguay", "Perú"],
        ["¿En qué continente está Egipto?", "África", "Asia", "Europa", "Oceanía"],
        ["¿Cuál es la capital de Alemania?", "Berlín", "Múnich", "Fráncfort", "Hamburgo"],
        ["¿Qué provincia es famosa por su Malbec y tiene el Aconcagua?", "Mendoza", "San Juan", "Salta", "La Rioja"],
        ["¿Qué ríos forman el Río de la Plata?", "Paraná y Uruguay", "Paraná y Paraguay", "Uruguay y Salado", "Paraná y Bermejo"],
        ["¿En qué provincia está la Quebrada de Humahuaca?", "Jujuy", "Salta", "Tucumán", "Catamarca"],
        ["¿Cuál es la capital de Perú?", "Lima", "Cusco", "Quito", "La Paz"],
        ["¿Qué país tiene más habitantes?", "India", "China", "Estados Unidos", "Indonesia"],
        ["¿Qué océano baña la costa argentina?", "El Atlántico", "El Pacífico", "El Índico", "El Ártico"],
        ["¿En qué provincia está Bariloche?", "Río Negro", "Neuquén", "Chubut", "Mendoza"],
        ["¿Cuál es la capital de Turquía?", "Ankara", "Estambul", "Esmirna", "Antalya"],
        ["¿Qué cordillera separa la Argentina de Chile?", "Los Andes", "Los Alpes", "Los Pirineos", "Las Rocosas"],
        ["¿Qué río pasa por Londres?", "El Támesis", "El Sena", "El Danubio", "El Rin"],
        ["¿Qué país tiene forma de bota?", "Italia", "Grecia", "España", "Portugal"],
        ["¿En qué provincia está Mar del Plata?", "Buenos Aires", "Río Negro", "Santa Fe", "Entre Ríos"],
        ["¿Cuál es la capital de Entre Ríos?", "Paraná", "Concordia", "Gualeguaychú", "Concepción del Uruguay"]
    ]
}

function azar(a, b) { return a + Math.floor(Math.random() * (b - a + 1)) }

// cuenta nueva: [pregunta, correcta, incorrecta x3, segundos para contestar]
// (tiempo según la cuenta: sumas, restas y cuadrados 30 s; multiplicar y dividir 40 s;
// porcentajes 45 s; se cuenta desde que la voz termina de leer la pregunta)
function matematica() {
    let t = azar(0, 5), p = "", c = 0, seg = [30, 30, 40, 40, 45, 30][t]
    if (t === 0) { let a = azar(12, 89), b = azar(12, 89); p = "¿Cuánto es " + a + " más " + b + "?"; c = a + b }
    else if (t === 1) { let a = azar(40, 150), b = azar(11, a - 5); p = "¿Cuánto es " + a + " menos " + b + "?"; c = a - b }
    else if (t === 2) { let a = azar(3, 12), b = azar(6, 15); p = "¿Cuánto es " + a + " por " + b + "?"; c = a * b }
    else if (t === 3) { let b = azar(3, 12), c0 = azar(4, 15); p = "¿Cuánto es " + (b * c0) + " dividido " + b + "?"; c = c0 }
    else if (t === 4) { let pc = [10, 20, 25, 50][azar(0, 3)], n = azar(2, 20) * 20; p = "¿Cuánto es el " + pc + " % de " + n + "?"; c = n * pc / 100 }
    else { let a = azar(4, 15); p = "¿Cuánto es " + a + " al cuadrado?"; c = a * a }
    let mal = []
    let saltos = [1, 2, 3, 5, 10, -1, -2, -3, -5, -10]
    while (mal.length < 3) {
        let x = c + saltos[azar(0, saltos.length - 1)]
        if (x >= 0 && x !== c && mal.indexOf(x) < 0) mal.push(x)
    }
    return [p, String(c), String(mal[0]), String(mal[1]), String(mal[2]), seg]
}
